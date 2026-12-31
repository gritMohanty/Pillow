import AVFoundation
import Bench
import Foundation

struct Problem: LocalizedError {
    let errorDescription: String?
    init(_ s: String) { errorDescription = s }
}
func now() -> Double { ProcessInfo.processInfo.systemUptime }
let canonical = AVAudioFormat(standardFormatWithSampleRate: Double(rate), channels: 1)!

func buffer(_ samples: ArraySlice<Float>) throws -> AVAudioPCMBuffer {
    guard let b = AVAudioPCMBuffer(pcmFormat:canonical,frameCapacity:AVAudioFrameCount(samples.count)) else {
        throw Problem("Could not allocate audio.")
    }
    b.frameLength = b.frameCapacity
    samples.withUnsafeBufferPointer { src in
        if let base = src.baseAddress { b.floatChannelData![0].update(from:base,count:src.count) }
    }
    return b
}

final class Convert {
    private let converter: AVAudioConverter
    init(_ from:AVAudioFormat, _ to:AVAudioFormat = canonical) throws {
        guard let c = AVAudioConverter(from:from,to:to) else { throw Problem("Unsupported audio format.") }
        converter = c
    }
    func apply(_ input:AVAudioPCMBuffer?) throws -> AVAudioPCMBuffer {
        let capacity = Double(input?.frameLength ?? 0) * converter.outputFormat.sampleRate / converter.inputFormat.sampleRate + 1024
        guard let out = AVAudioPCMBuffer(pcmFormat:converter.outputFormat,frameCapacity:AVAudioFrameCount(capacity)) else {
            throw Problem("Could not allocate conversion buffer.")
        }
        var error:NSError?, sent = false
        let status = converter.convert(to:out,error:&error) { _,state in
            guard let input else {state.pointee = .endOfStream; return nil}
            if sent {state.pointee = .noDataNow; return nil}
            sent = true; state.pointee = .haveData; return input
        }
        if status == .error || error != nil { throw Problem("Audio conversion failed.") }
        return out
    }
}
func readClip(_ url:URL) throws -> [Float] {
    let file = try AVAudioFile(forReading:url)
    let format = file.processingFormat
    guard format.sampleRate >= 8000, file.length > 0, Double(file.length)/format.sampleRate <= 4500,
          let block = AVAudioPCMBuffer(pcmFormat:format,frameCapacity:32768) else {
        throw Problem("Choose a nonempty recording of up to 75 minutes.")
    }
    let convert = try Convert(format)
    var pcm = [Float]()
    while true {
        try Task.checkCancellation()
        try file.read(into:block)
        let end = block.frameLength == 0
        let b = try convert.apply(end ? nil : block)
        pcm.append(contentsOf:UnsafeBufferPointer(start:b.floatChannelData![0],count:Int(b.frameLength)))
        guard pcm.count <= maxSamples else { throw Problem("The clip exceeds the 75-minute memory limit.") }
        if end { break }
    }
    guard pcm.count >= rate/3 else { throw Problem("Choose a longer clip.") }
    return pcm
}

// Only this object owns the microphone. It is never instantiated for replay or tests.
final class Capture {
    private let engine = AVAudioEngine()
    private let lock = NSLock()
    private var pcm = [Float]()
    private var converter: Convert?
    private var failure:String?
    private var first:Double?, start:Double = 0, lastBuffer:Double = 0
    private var expected:AVAudioFramePosition?
    private var active = false
    func begin() throws {
        let node = engine.inputNode
        let format = node.outputFormat(forBus:0)
        guard format.sampleRate > 0, format.channelCount > 0 else {throw Problem("No microphone is available.")}
        let c = try Convert(format)
        converter = c
        start = now();lastBuffer=start
        node.installTap(onBus:0,bufferSize:2048,format:format) { [weak self] input, time in
            guard let self else {return}
            self.lock.lock(); defer {self.lock.unlock()}
            guard self.failure == nil else {return}
            if time.isSampleTimeValid {
                if let expected = self.expected, time.sampleTime != expected {
                    self.failure = "Microphone sample gap detected. This take is incomplete."
                    return
                }
                self.expected = time.sampleTime + AVAudioFramePosition(input.frameLength)
            }
            self.lastBuffer = now()
            if self.first == nil { self.first = now()-self.start }
            do {try self.append(c.apply(input))}
            catch { self.failure = "Audio capture was interrupted." }
        }
        active = true
        do {try engine.start()} catch { _ = stop(); throw error }
    }
    private func append(_ b: AVAudioPCMBuffer) {
        let n = min(maxSamples-pcm.count,Int(b.frameLength))
        pcm.append(contentsOf:UnsafeBufferPointer(start:b.floatChannelData![0],count:n))
        if pcm.count == maxSamples {failure = "Reached the 75-minute memory limit."}
    }
    var state:(Int,String?) {
        lock.lock(); defer{lock.unlock()}
        return (pcm.count,failure ?? (engine.isRunning && now()-lastBuffer<5 ? nil : "The microphone stopped delivering audio."))
    }
    func stop() -> ([Float],Double?) {
        if active {engine.inputNode.removeTap(onBus:0); engine.stop(); active=false}
        lock.lock(); defer{lock.unlock()}
        if let c = converter, let tail = try? c.apply(nil) {append(tail)}
        converter = nil
        return (pcm,first)
    }
}

@MainActor final class Player {
    private var engine:AVAudioEngine?
    private var node:AVAudioPlayerNode?
    func stop() {node?.stop();engine?.stop();node=nil;engine=nil}
    func play(_ pcm:[Float], from seconds:Double, done:@escaping ()->Void) throws {
        stop()
        let offset = min(pcm.count-1,Int(seconds*Double(rate)))
        let e = AVAudioEngine(), p = AVAudioPlayerNode()
        e.attach(p); e.connect(p,to:e.mainMixerNode,format:canonical)
        let b = try buffer(pcm[offset...])
        try e.start(); engine=e; node=p
        p.scheduleBuffer(b,completionCallbackType:.dataPlayedBack) { [weak self,weak p] _ in
            DispatchQueue.main.async {
                guard let self, let p, self.node === p else {return}
                self.stop(); done()
            }
        }
        p.play()
    }
}
