import AppKit
import AVFoundation
import FluidAudio

// The tap owns the converter while running. No audio files or full-session arrays.
private final class VoiceInput: @unchecked Sendable {
    private let engine = AVAudioEngine()
    private let lock = NSLock()
    private var converter: AVAudioConverter?
    private var expected: AVAudioFramePosition?
    private var last = ProcessInfo.processInfo.systemUptime
    private var failure: String?
    private var watching: Timer?
    private let channel = AsyncStream<[Float]>.makeStream(bufferingPolicy:.bufferingOldest(120))
    var stream: AsyncStream<[Float]> { channel.stream }

    func start(interrupted:@escaping (String)->Void) throws {
        let node = engine.inputNode
        let source = node.outputFormat(forBus:0)
        guard source.sampleRate > 0, source.channelCount > 0,
              let target = AVAudioFormat(standardFormatWithSampleRate:16000,channels:1),
              let convert = AVAudioConverter(from:source,to:target) else {
            throw Problem("No usable microphone. Check Sound settings.")
        }
        converter = convert
        node.installTap(onBus:0,bufferSize:2048,format:source) { [weak self] buffer, time in
            self?.receive(buffer,time)
        }
        do { try engine.start() } catch {
            _ = stop()
            throw Problem("Couldn’t start the microphone. Check Sound settings.")
        }
        watching = Timer.scheduledTimer(withTimeInterval:0.5,repeats:true) { [weak self] _ in
            guard let self else { return }
            self.lock.lock()
            let error = self.failure, elapsed = ProcessInfo.processInfo.systemUptime - self.last
            self.lock.unlock()
            if let error { interrupted(error) }
            else if elapsed > 5 || !self.engine.isRunning { interrupted("The microphone disconnected or stopped responding.") }
        }
    }
    private func receive(_ buffer:AVAudioPCMBuffer,_ time:AVAudioTime) {
        lock.lock(); defer { lock.unlock() }
        guard failure == nil, converter != nil else { return }
        last = ProcessInfo.processInfo.systemUptime
        if time.isSampleTimeValid {
            if let expected, time.sampleTime != expected {
                failure = "Microphone audio skipped. Check the last phrase."
                return
            }
            expected = time.sampleTime + AVAudioFramePosition(buffer.frameLength)
        }
        convert(buffer)
    }
    private func convert(_ input:AVAudioPCMBuffer?) {
        guard let converter else { return }
        let size = Double(input?.frameLength ?? 0) * 16000 / converter.inputFormat.sampleRate + 1024
        guard let out = AVAudioPCMBuffer(pcmFormat:converter.outputFormat,frameCapacity:AVAudioFrameCount(size)) else {
            failure = "Couldn’t allocate microphone memory."
            return
        }
        var error:NSError?, sent = false
        let status = converter.convert(to:out,error:&error) { _,state in
            guard let input else { state.pointee = .endOfStream; return nil }
            if sent { state.pointee = .noDataNow; return nil }
            sent = true; state.pointee = .haveData; return input
        }
        guard status != .error, error == nil else { failure = "Microphone conversion failed."; return }
        if out.frameLength > 0 {
            let pcm = Array(UnsafeBufferPointer(start:out.floatChannelData![0],count:Int(out.frameLength)))
            if case .dropped = channel.continuation.yield(pcm) {
                failure = "Dictation fell behind. Check your last phrase before restarting."
            }
        }
    }
    func stop() -> String? {
        watching?.invalidate(); watching = nil
        engine.inputNode.removeTap(onBus:0)
        engine.stop()
        lock.lock(); defer { lock.unlock() }
        if failure == nil { convert(nil) }
        converter = nil
        channel.continuation.finish()
        return failure
    }
}

// A pause seals a phrase, never the session. Keep pre-roll for soft onsets.
// Prefer a short breath near the end of the model window during continuous speech.
private struct PhraseBuffer {
    let settings: PillowVoice
    let gate:Float
    var samples = [Float]()
    var voiced = 0, quiet = 0, previewAt = 0
    init(_ prefs:PillowVoice) {
        settings = prefs
        gate = Float(pow(10,prefs.thresholdDB/10))
    }
    mutating func append(_ frame:ArraySlice<Float>) -> Bool {
        let speech = frame.reduce(Float(0)) { $0 + $1*$1 } > gate * Float(frame.count)
        samples.append(contentsOf:frame)
        if speech {
            voiced += frame.count
            quiet = 0
        } else if voiced == 0 {
            if samples.count > 4800 { samples.removeFirst(samples.count-4800) }
        } else {
            quiet += frame.count
        }
        return quiet >= Int(settings.silence * 16000) ||
            (samples.count >= 16000*10 && quiet >= 5120) || samples.count >= 16000*14
    }
    // At the window limit, use the last short breath when one exists.
    // Decode the tail in the next phrase, without overlapping or losing samples.
    private func splitPoint() -> Int {
        guard samples.count >= 16000*14 else {return samples.count}
        var gap = 0
        for end in stride(from:samples.count,through:16000*11,by:-320) {
            let energy = samples[(end-320)..<end].reduce(Float(0)) { $0 + $1*$1 }
            gap = energy <= gate*320 ? gap+320 : 0
            if gap >= 1600 {return end+480}
        }
        return samples.count
    }
    mutating func take(final:Bool) -> [Float]? {
        var pcm:[Float]
        if final {
            let cut = splitPoint()
            let tail = samples[cut...]
            pcm = voiced >= 960 ? Array(samples[..<cut]) : []
            self = PhraseBuffer(settings)
            for i in stride(from:tail.startIndex,to:tail.endIndex,by:320) {
                _ = append(tail[i..<min(i+320,tail.endIndex)])
            }
        } else {
            guard voiced >= 960, quiet < 4000, samples.count - previewAt >= Int(settings.preview * 16000) else {return nil}
            previewAt = samples.count
            pcm = samples
        }
        guard !pcm.isEmpty else {return nil}
        if pcm.count < 8000 {pcm.append(contentsOf:repeatElement(0,count:8000-pcm.count))}
        return pcm
    }
}

private func listen(_ input:AsyncStream<[Float]>, _ asr:AsrManager, _ prefs:PillowVoice,
                    emit:@escaping @MainActor (String,String)->Void) async throws {
    var phrase = PhraseBuffer(prefs)
    func decode(_ samples:[Float]?, final:Bool) async throws {
        guard let samples else {return}
        try Task.checkCancellation()
        var state = try TdtDecoderState(decoderLayers:AsrModelVersion.ultra.decoderLayers)
        let result = try await asr.transcribe(samples,decoderState:&state)
        try Task.checkCancellation()
        await emit(final ? "final" : "partial",result.text)
    }
    for await pcm in input {
        try Task.checkCancellation()
        for i in stride(from:0,to:pcm.count,by:320) {
            if phrase.append(pcm[i..<min(i+320,pcm.count)]) {
                try await decode(phrase.take(final:true),final:true)
            }
        }
        try await decode(phrase.take(final:false),final:false)
    }
    try await decode(phrase.take(final:true),final:true)
}

@MainActor final class VoiceSession {
    let id:String
    private let emit:(String,String)->Void
    private var task:Task<Void,Never>?
    private var input:VoiceInput?
    private var stopping = false
    private var warning = ""
    init(id:String,emit:@escaping (String,String)->Void) {
        self.id = id
        self.emit = emit
    }
    func start(title:String) {
        task = Task { [weak self] in
            guard let self else {return}
            do {
                let prefs:PillowVoice
                do {
                    let path = "Library/Containers/\(PillowVoice.labID)/Data/Library/Application Support/\(PillowVoice.filename)"
                    prefs = try PillowVoice.read(fm.homeDirectoryForCurrentUser.appendingPathComponent(path))
                } catch { throw Problem("Can’t read dictation settings. Check access and save them again in Dictation Lab.") }
                guard await AVCaptureDevice.requestAccess(for:.audio) else {
                    throw Problem("Allow Pillow in System Settings → Privacy & Security → Microphone.")
                }
                try Task.checkCancellation()
                let terms = try prefs.hints(for:title)
                let folder = support.appendingPathComponent("Models/ParakeetUltra")
                emit("loading","")
                let asr = try await Task.detached(priority:.userInitiated) {
                    AppLogger.minimumLevel = .fault
                    AppLogger.mirrorsToConsole = false
                    do {
                        let models = try AsrModels.loadLocal(from:folder,version:.ultra,encoderComputeUnits:.cpuAndNeuralEngine)
                        let manager = AsrManager(models:models)
                        await manager.setCustomVocabulary(terms.map{CustomVocabularyTerm(text:$0,weight:Float(prefs.weight))})
                        return manager
                    } catch {throw Problem("Parakeet Ultra couldn’t load. Check Pillow’s local model folder.")}
                }.value
                try Task.checkCancellation()
                guard NSApp.isActive else {throw CancellationError()}
                let mic = VoiceInput()
                try mic.start { [weak self] error in
                    self?.warning = error
                    self?.stop()
                }
                input = mic
                emit("ready",prefs.commands ? "commands" : "")
                try await listen(mic.stream,asr,prefs,emit:emit)
            } catch is CancellationError {
            } catch {
                if !Task.isCancelled {
                    warning = (error as? Problem)?.message ?? "Parakeet stopped. Check the last phrase."
                }
            }
            closeInput()
            emit("end",warning)
            task = nil
        }
    }
    private func closeInput() {
        if let message = input?.stop() {warning = message}
        input = nil
    }
    func stop() {
        guard !stopping else { return }
        stopping = true
        emit("stopping","")
        if input == nil {task?.cancel()}
        closeInput()
    }
    func lostFocus() {
        if input != nil {stop()}
    }
    func abort() {
        task?.cancel()
        closeInput()
    }
}
