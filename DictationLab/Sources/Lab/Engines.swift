import Foundation
import Bench
import FluidAudio
import Speech
import AVFoundation
import LocalBridge

enum Engine:String,CaseIterable,Codable,Identifiable {
    case ultra = "Parakeet Ultra", apple = "Apple SpeechAnalyzer", turbo = "Whisper Turbo"
    var id: Self {self}
    var detail:String {
        switch self {
        case .ultra: return "FluidAudio 0.18.8  ·  Core ML folder"
        case .apple: return "SpeechTranscriber  ·  Installed locales"
        case .turbo: return "whisper.cpp 1.9.6  ·  large-v3-turbo.bin"
        }
    }
}
enum Speed:String,CaseIterable,Codable {case realtime = "Real time", batch = "Fast replay"}
enum Load:String,CaseIterable,Codable {case off = "Unloaded", idle = "Idle", active = "Generating", unknown = "Unverified"}
struct Setup {
    let engine:Engine, location:URL?, locale:String, language:String, hints:[String], speed:Speed
}
struct Trace:Codable {
    var firstText:Double?, firstAfterVoice:Double?, medianUpdate:Double?, medianFinalLag:Double?, maxFinalLag:Double?
    var updates = 0, revisions = 0, forcedCuts = 0
    var loadSeconds = 0.0, replaySeconds = 0.0, finishDelay:Double?
    var avgCPU = 0.0, peakCPU = 0.0, baseMB = 0.0, readyMB = 0.0, peakMB = 0.0, endMB = 0.0
    var swapChangeMB:Double?, thermalPeak = 0
    var windowConfidence:Double?, timedTokens = 0
}
struct Output {
    let text:String, stats:Trace
}
typealias ProgressUpdate = @Sendable (Double,String)->Void
func median(_ numbers:[Double]) -> Double? {
    let n = numbers.count
    if n == 0 { return nil }
    let s = numbers.sorted()
    return (s[n/2]+s[(n-1)/2])/2
}
private final class Sampler {
    private let first = lab_read(), start = now()
    private let lock = NSLock()
    private var last:LabReading, stamp:Double, cpu = 0.0, memory = 0.0, heat = 0
    private let timer = DispatchSource.makeTimerSource(queue:.global(qos:.utility))
    init() {
        last=first; stamp=start; memory=first.memory
        timer.schedule(deadline:.now()+0.25,repeating:0.25)
        timer.setEventHandler { [weak self] in self?.sample() }
        timer.resume()
    }
    deinit {timer.cancel()}
    func sample(){
        lock.lock();defer{lock.unlock()}
        let r=lab_read(), t=now()
        if t-stamp > 0.05 {
            cpu=max(cpu,100*(r.cpu-last.cpu)/(t-stamp))
            last=r; stamp=t
        }
        memory=max(memory,r.memory)
        heat=max(heat,ProcessInfo.processInfo.thermalState.rawValue)
    }
    func finish(_ trace:inout Trace){
        timer.cancel();sample()
        lock.lock();defer{lock.unlock()}
        let end=lab_read()
        trace.avgCPU = 100*(end.cpu-first.cpu)/max(now()-start,0.001)
        trace.peakCPU=max(cpu,trace.avgCPU);trace.thermalPeak=heat
        trace.baseMB=first.memory;trace.endMB=end.memory;trace.peakMB=max(memory,trace.readyMB)
        if first.swap >= 0 && end.swap >= 0 { trace.swapChangeMB=end.swap-first.swap }
    }
}

private final class Timeline {
    let duration:Double, realtime:Bool, report:ProgressUpdate, onset:Double?
    var start=0.0, stats=Trace()
    var intervals=[Double](), lags=[Double](), lastTime:Double?, lastText=""
    init(_ samples:Int,_ setup:Setup,_ onset:Double?,_ report:@escaping ProgressUpdate){
        duration=Double(samples)/Double(rate);realtime=setup.speed == .realtime
        self.onset=onset; self.report=report
    }
    func ready(_ load:Double){
        stats.loadSeconds=now()-load;stats.readyMB=lab_read().memory;start=now()
    }
    func pace(_ sample:Int) async throws {
        try Task.checkCancellation()
        if realtime {
            let delay=Double(sample)/Double(rate)-(now()-start)
            if delay > 0 {try await Task.sleep(for:.seconds(delay))}
        }
    }
    func event(_ text:String, at position:Double, finalEnd:Double? = nil){
        let t=now()-start
        if !text.isEmpty && text != lastText {
            if realtime && stats.firstText == nil {
                stats.firstText=t
                if let onset, t >= onset {stats.firstAfterVoice=t-onset}
            }
            if realtime, let lastTime { intervals.append(t-lastTime) }
            if !lastText.isEmpty && !text.hasPrefix(lastText) {stats.revisions+=1}
            stats.updates+=1;lastTime=t;lastText=text
        }
        if let finalEnd {
            if realtime && !text.isEmpty {lags.append(max(0,t-finalEnd))}
            lastText="";lastTime=nil
        }
        report(min(1,position/duration),String(text.suffix(260)))
    }
    func finish(_ sampler:Sampler)->Trace {
        stats.replaySeconds=now()-start
        if realtime {stats.finishDelay=max(0,stats.replaySeconds-duration)}
        stats.medianUpdate=median(intervals);stats.medianFinalLag=median(lags);stats.maxFinalLag=lags.max()
        sampler.finish(&stats)
        return stats
    }
}

private final class Turbo {
    let handle:UnsafeMutableRawPointer
    init(_ url:URL)throws{
        guard let h=turbo_open(url.path) else {throw Problem("Select a valid local whisper.cpp large-v3-turbo GGML model.")}
        handle=h
    }
    deinit{turbo_close(handle)}
    func decode(_ audio:[Float],_ hints:String,_ language:String)throws->String{
        try audio.withUnsafeBufferPointer { samples in
            guard let str=turbo_read(handle,samples.baseAddress,Int32(samples.count),hints,language)
            else {throw Problem("Whisper failed while decoding a window.")}
            return String(cString:str)
        }
    }
}

func runEngine(_ setup:Setup, pcm:[Float], onset:Double?, progress:@escaping ProgressUpdate) async throws -> Output {
    try Task.checkCancellation()
    let timeline = Timeline(pcm.count,setup,onset,progress)
    let chunks = setup.engine == .apple ? [] : windows(pcm)
    let monitor = Sampler(), load=now()
    if setup.engine == .apple {
        return try await runApple(setup,pcm,timeline,monitor,load)
    }
    guard let url=setup.location else {throw Problem("Choose local model files first.")}
    let manager:AsrManager?, turbo:Turbo?
    switch setup.engine {
    case .ultra:
        let models=try AsrModels.loadLocal(from:url,version:.ultra,encoderComputeUnits:.cpuAndNeuralEngine)
        let asr=AsrManager(models:models)
        await asr.setCustomVocabulary(setup.hints.map{CustomVocabularyTerm(text:$0)})
        manager=asr;turbo=nil
    case .turbo: turbo=try Turbo(url);manager=nil
    case .apple: throw Problem("Unexpected recognition configuration.")
    }
    let prompt=setup.hints.joined(separator:", ")
    timeline.ready(load)
    var finals=[String](),confidences=[Double]()
    for part in chunks {
        let range=part.samples, end=range.upperBound
        let step=timeline.realtime ? 8000 : 13*rate
        var cursor=range.lowerBound
        if part.forced {timeline.stats.forcedCuts+=1}
        while cursor < end {
            cursor=min(cursor+step,end)
            try await timeline.pace(cursor)
            let final = cursor == end
            // Skip stale previews if inference falls behind. Never skip a final window.
            if !final && now()-timeline.start > Double(cursor+step)/Double(rate) {continue}
            var slice=Array(pcm[range.lowerBound..<cursor])
            if slice.count < 8000 {slice.append(contentsOf:repeatElement(0,count:8000-slice.count))}
            var text:String
            if let manager {
                var state=try TdtDecoderState(decoderLayers:AsrModelVersion.ultra.decoderLayers)
                let result=try await manager.transcribe(slice,decoderState:&state)
                text=result.text
                if final {
                    if result.confidence.isFinite {confidences.append(Double(result.confidence))}
                    timeline.stats.timedTokens += result.tokenTimings?.count ?? 0
                }
            } else if let turbo {
                text=try turbo.decode(slice,prompt,setup.language)
            } else {throw Problem("Recognition unavailable.")}
            try Task.checkCancellation()
            text=text.trimmingCharacters(in:.whitespacesAndNewlines)
            if final && !text.isEmpty {finals.append(text)}
            let position=Double(cursor)/Double(rate)
            timeline.event(text,at:position,finalEnd:final ? Double(part.lastVoice ?? cursor)/Double(rate) : nil)
        }
    }
    timeline.stats.windowConfidence=median(confidences)
    return Output(text:finals.joined(separator:" "),stats:timeline.finish(monitor))
}

func appleModule(_ locale:Locale)->SpeechTranscriber {
    SpeechTranscriber(locale:locale,transcriptionOptions:[],reportingOptions:[.volatileResults],attributeOptions:[.audioTimeRange,.transcriptionConfidence])
}
private func runApple(_ setup:Setup,_ pcm:[Float],_ timeline:Timeline,_ monitor:Sampler,_ load:Double) async throws -> Output {
    guard SpeechTranscriber.isAvailable, let locale = await SpeechTranscriber.installedLocales.first(where:{$0.identifier == setup.locale}) else {
        throw Problem("No installed Apple speech asset for the selected locale.")
    }
    let transcriber=appleModule(locale)
    guard await AssetInventory.status(forModules:[transcriber]) == .installed,
          let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith:[transcriber])
    else {throw Problem("Apple’s on-device asset is unavailable. No download requested.")}
    let analyzer=SpeechAnalyzer(modules:[transcriber])
    let convert = try Convert(canonical,format)
    try await analyzer.prepareToAnalyze(in:format)
    let (stream,input)=AsyncStream.makeStream(of:AnalyzerInput.self)
    try await analyzer.start(inputSequence:stream)
    timeline.ready(load)
    let collector=Task { () throws -> String in
        var text=""
        for try await result in transcriber.results {
            let part=String(result.text.characters)
            let end=CMTimeRangeGetEnd(result.range).seconds
            let pos=end.isFinite ? end : 0
            timeline.event(part,at:pos,finalEnd:result.isFinal ? pos : nil)
            if result.isFinal {text+=part}
        }
        return text.trimmingCharacters(in:.whitespacesAndNewlines)
    }
    do {
        let step=timeline.realtime ? 1600 : 16000
        for i in stride(from:0,to:pcm.count,by:step) {
            let j=min(i+step,pcm.count)
            try await timeline.pace(j)
            let b=try convert.apply(buffer(pcm[i..<j]))
            if b.frameLength > 0 {input.yield(AnalyzerInput(buffer:b))}
        }
        let b=try convert.apply(nil)
        if b.frameLength > 0 {input.yield(AnalyzerInput(buffer:b))}
        input.finish()
        try await analyzer.finalizeAndFinishThroughEndOfInput()
        let result=try await collector.value
        return Output(text:result,stats:timeline.finish(monitor))
    } catch {
        input.finish();collector.cancel();await analyzer.cancelAndFinishNow();_ = await collector.result
        throw error
    }
}
