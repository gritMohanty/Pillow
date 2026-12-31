import SwiftUI
import Speech
import AVFoundation
import Bench
import UniformTypeIdentifiers

enum Page:String,CaseIterable {case setup="Experiment", review="Blind review", scores="Scorecard", models="Engines", dictation="Pillow dictation"
    var icon:String {
        switch self {case .setup:"waveform";case .review:"pencil.and.list.clipboard";case .scores:"chart.bar.xaxis";case .models:"cpu";case .dictation:"mic"}
    }
}
enum Script:String,CaseIterable,Codable {
    case voice="1,000-word fiction", prose="Fiction", pause="Pause recovery", dialogue="Dialogue", commands="Commands", hindi="Hindi & English", free="Free dictation"
    var reference:String {
        switch self {
        case .voice: Reading.reference
        case .prose: "The last bus to Bhubaneswar had gone. Mrinalini stood under the awning with a paper bag of guavas, counting the lights on the far side of the river.\n\nOne. Two. Two again.\n\nShe knew that house. Knew the cracked blue gate, the loose stone by the well. And yet here she was, asking a stranger for directions."
        case .pause: "The gate was open. Blue silk caught on the hinge. Nobody moved. Seven lamps still burned. Kavi turned back. Under the staircase, a shoe. Only one."
        case .dialogue: "“You said you would wait,” said Kavi.\n\n“I did. I did wait.”\n\n“Then why is the boat gone?”\n\nMrinalini looked away. “Because the river took it.”"
        case .commands: "“Kavi, wait.”\n\nThe gate was open—again."
        case .hindi: "At the corner, Kavi stopped. बस दो मिनट, he said. I’ll be right back."
        case .free: ""
        }
    }
    var cue:String {
        switch self {
        case .pause: "After each sentence, pause for 1, 5, 15, 30, 60 and 120 seconds respectively. Check each following phrase."
        case .commands: "Say “command open quote Kavi command comma wait command full stop command close quote command paragraph the gate was open command em dash again command full stop”."
        case .free: "Speak naturally. Add an exact reference before running if you want automatic scoring."
        default: "Read naturally. Edit the reference to match what you actually said before running."
        }
    }
}
let weights = [40,25,10,10,10,5]
let criteria = ["Ease of correction","Voice & pauses","Names","Responsiveness","Formatting","Efficiency"]
struct Review:Codable {
    var seconds:Double?, changes:Int?, correctedWords:Int?
    var dropped:Int?, interruptions:Int?, falseCommands:Int?, hallucinations:Int?
    var gemmaTPS:Double?, gpu:Double?, ane:Double?, watts:Double?, typingMS:Double?
    var ratings = Array(repeating:0,count:6)
    var weighted:Double? {
        guard ratings.allSatisfy({$0>0}) else {return nil}
        return Double(zip(weights,ratings).reduce(0){$0+$1.0*$1.1})/5
    }
}
struct Report:Codable {
    let group:UUID, clip:UUID, engine:Engine, speed:Speed, load:Load, script:Script, duration:Double
    let locale:String, hints:Int, commands:Bool, micSeconds:Double?, pauses:Pauses, stats:Trace, score:Score?
    let rawScore:Score?
    var modelBytes:Int64?
    var glossaryCount=0
    var wordErrorRatePercent:Double?
    var weightedRating:Double?
    var minutesPerThousand:Double?
    var editsPerThousand:Double?
    var correctedWordsPerMinute:Double?
    var summary:Report {
        var value=self
        value.wordErrorRatePercent=score?.wer
        value.weightedRating=review.weighted
        if let count=review.correctedWords, count>0, let seconds=review.seconds, let edits=review.changes {
            value.minutesPerThousand=seconds*1000/60/Double(count)
            value.editsPerThousand=Double(edits)*1000/Double(count)
            value.correctedWordsPerMinute=Double(count)*60/(duration+seconds)
        }
        return value
    }
    var openingMatches:[Bool]?
    var review=Review()
    var os=ProcessInfo.processInfo.operatingSystemVersionString
    var fluidAudio="0.18.8", whisper="1.9.6"
}
struct Trial:Identifiable {
    let id=UUID(), raw:String, base:String, ref:String
    var edited:String, report:Report
}
struct Clip {
    let id=UUID(), pcm:[Float], pauses:Pauses, bars:[Float], micSeconds:Double?
    var duration:Double {Double(pcm.count)/Double(rate)}
    init(_ pcm:[Float],mic:Double?=nil){
        self.pcm=pcm; micSeconds=mic; pauses=Pauses(pcm)
        let block=max(1,pcm.count/160)
        bars = stride(from:0,to:pcm.count,by:block).map { i in
            var peak:Float=0
            for j in stride(from:i,to:min(i+block,pcm.count),by:max(1,block/1000)) {peak=max(peak,abs(pcm[j]))}
            return min(1,sqrt(peak))
        }
    }
}

@MainActor final class LabState:ObservableObject {
    let pillowSettings = PillowSettings()
    @Published var page=Page.setup
    @Published var clearing=false
    @Published var externalInputs=[String:String]()
    @Published var selectedGroup:UUID?
    @Published var selected=0
    @Published var script=Script.voice
    @Published var reference=Reading.reference
    @Published var glossary=Reading.glossary
    @Published var editingReference=false
    @Published var pauseCue:Int?
    @Published var pauseBegan=0.0
    @Published var takeNumber=0
    private var otherGlossary="Mrinalini, Bhubaneswar, Kavi"
    @Published var useHints=false
    @Published var commands=false
    @Published var speed=Speed.realtime
    @Published var load=Load.unknown
    @Published var appleLocales=[String]()
    @Published var missingApple=false
    @Published var locale=""
    @Published var language="en"
    @Published var scanned=false
    @Published var urls=[Engine:URL]()
    @Published var enabled=Set<Engine>()
    @Published var clip:Clip?
    @Published var recording=false
    @Published var playing=false
    @Published var position=0.0
    @Published var captured=0.0
    @Published var work=""
    @Published var fraction=0.0
    @Published var preview=""
    @Published var error=""
    @Published var failures=[String]()
    @Published var trials=[Trial]()
    @Published var reveal=false
    @Published var editing=false
    @Published var reviewStart=0.0
    var task:Task<Void,Never>?, currentRun:UUID?, capture:Capture?
    private var player=Player(), poll:Task<Void,Never>?, playback:Task<Void,Never>?
    var busy:Bool { !work.isEmpty }
    var locked:Bool {busy || recording || editing}
    var engines:[Engine] {Engine.allCases.filter{enabled.contains($0) && ready($0)}}
    func ready(_ e:Engine)->Bool {e == .apple ? !locale.isEmpty : urls[e] != nil}
    static let ultraComponents = ["Encoder.mlmodelc","Preprocessor.mlmodelc","Decoder.mlmodelc","JointDecisionv3.mlmodelc","parakeet_vocab.json"]
    private var foundLocalModels = false
    private func findLocalModels() {
        guard !foundLocalModels else {return}
        foundLocalModels=true
        let root=URL.applicationSupportDirectory.appending(path:"Models",directoryHint:.isDirectory)
        let ultra=root.appending(path:"ultra",directoryHint:.isDirectory)
        let turbo=root.appending(path:"turbo/ggml-large-v3-turbo.bin",directoryHint:.notDirectory)
        if Self.ultraComponents.allSatisfy({FileManager.default.isReadableFile(atPath:ultra.appendingPathComponent($0).path)}) {
            urls[.ultra]=ultra;enabled.insert(.ultra)
        }
        if FileManager.default.isReadableFile(atPath:turbo.path) {
            urls[.turbo]=turbo;enabled.insert(.turbo)
        }
    }
    func scan() async {
        findLocalModels()
        guard !scanned else {return}
        appleLocales=[];locale="";missingApple=false;enabled.remove(.apple)
        if SpeechTranscriber.isAvailable {
            var readyLocales:[String]=[]
            for available in await SpeechTranscriber.installedLocales {
                let module=appleModule(available)
                if await AssetInventory.status(forModules:[module]) == .installed {
                    readyLocales.append(available.identifier)
                } else if available.identifier.replacingOccurrences(of:"-",with:"_") == "en_IN" {
                    missingApple=true
                }
            }
            appleLocales=readyLocales.sorted()
            if let best=["en_IN","en_GB","en_US"].compactMap({ pref in appleLocales.first{$0.replacingOccurrences(of:"-",with:"_") == pref} }).first ?? appleLocales.first {
                locale=best;enabled.insert(.apple)
            }
        }
        scanned=true
    }
    func pickEngine(_ e:Engine) {
        let p=NSOpenPanel();p.canChooseDirectories=e == .ultra;p.canChooseFiles=e == .turbo
        p.message=e == .ultra ? "Choose the local Parakeet Ultra folder containing compiled Core ML models." : "Choose a trusted local ggml-large-v3-turbo .bin file."
        guard p.runModal() == .OK, let u=p.url else{return}
        if e == .ultra {
            let names=Self.ultraComponents
            if let missing=names.first(where:{!FileManager.default.fileExists(atPath:u.appendingPathComponent($0).path)}) {
                error="Missing "+missing+". Choose the directory containing the Ultra components.";return
            }
        } else if u.pathExtension.lowercased() != "bin" {error="Select a .bin file.";return}
        urls[e]=u;enabled.insert(e)
    }
    func changeScript(_ next:Script) {
        if script != .voice {otherGlossary=glossary}
        script=next;reference=next.reference;commands=next == .commands
        editingReference=false;pauseCue=nil
        glossary=next == .voice ? Reading.glossary : otherGlossary
        if next == .voice {useHints=false}
    }
    func importAudio() {
        let p=NSOpenPanel();p.allowedContentTypes=[.audio];p.canChooseDirectories=false
        guard p.runModal() == .OK,let u=p.url else{return}
        prepare {try readClip(u)}
    }
    func prepare(mic:Double?=nil,_ get:@escaping @Sendable ()throws->[Float]){
        work="Preparing audio";stopPlaying()
        task=Task.detached(priority:.userInitiated){ [weak self] in
            do {
                let audio=try get()
                guard audio.count >= rate/3 else {throw Problem("The take was too short. Please try again.")}
                let c=Clip(audio,mic:mic)
                try Task.checkCancellation()
                await self?.finishClip(c,nil)
            } catch {await self?.finishClip(nil,error is CancellationError ? nil : "Could not prepare this take. Choose readable local audio between 0.34 seconds and 75 minutes.")}
        }
    }
    func finishClip(_ c:Clip?,_ message:String?) {
        if let c {clip=c; position=0;selectedGroup=nil}
        if let message {error=message}
        work="";task=nil
    }
    func record() {
        stopPlaying();work="Waiting for microphone access"
        task=Task {
            let allowed=await AVCaptureDevice.requestAccess(for:.audio)
            work="";task=nil
            guard !Task.isCancelled else{return}
            guard allowed else {error="Enable microphone access in System Settings → Privacy & Security → Microphone.";return}
            do {
                let mic=Capture();try mic.begin();capture=mic
                pauseCue=nil;takeNumber+=1;captured=0;recording=true
                poll=Task {
                    while !Task.isCancelled {
                        let (count,issue)=mic.state;captured=Double(count)/Double(rate)
                        if let issue {self.error=issue;stopRecording();return}
                        try? await Task.sleep(for:.milliseconds(125))
                    }
                }
            } catch {self.error="Unable to start the microphone. Check the input device and permissions."}
        }
    }
    func stopRecording(){
        guard let capture else{return}
        poll?.cancel();poll=nil;let (pcm,latency)=capture.stop()
        self.capture=nil;recording=false;pauseCue=nil;prepare(mic:latency){pcm}
    }
    func stopPlaying(){playback?.cancel();player.stop();playing=false}
    func togglePlayback(){
        if playing {stopPlaying();return}
        guard let clip else{return}
        if position >= clip.duration-0.02 {position=0}
        do {
            try player.play(clip.pcm,from:position) { [weak self] in self?.stopPlaying();self?.position=0 }
            playing=true
            let start=now()-position
            playback=Task {
                while !Task.isCancelled {
                    position=min(clip.duration,now()-start)
                    try? await Task.sleep(for:.milliseconds(160))
                }
            }
        } catch {self.error="Cannot play this take."}
    }
    func run(){
        guard let clip,!engines.isEmpty,!locked else{return}
        stopPlaying()
        let list=phrases(glossary)
        guard list.count <= 100, list.allSatisfy({$0.count <= 80}), reference.count <= 160000 else {
            error="Use at most 100 short names (80 characters each) and 160,000 reference characters.";return
        }
        let configs=engines.shuffled().map{Setup(engine:$0,location:urls[$0],locale:locale,language:language,hints:useHints && $0 != .apple ? list : [],speed:speed)}
        let group=UUID(), ref=reference, tag=script, condition=load, formatCommands=commands
        failures=[];work="Starting comparison";currentRun=group;selectedGroup=nil;fraction=0;preview="";reveal=false
        let startIndex=trials.count
        task=Task.detached(priority:.userInitiated){ [weak self] in
            for (i,config) in configs.enumerated(){
                if Task.isCancelled {break}
                await self?.advance(group,"Pass \(i+1) of \(configs.count)",0,"")
                do {
                    let out=try await runEngine(config,pcm:clip.pcm,onset:clip.pauses.firstSpeech) { [weak self] value, text in
                        Task { @MainActor in self?.advance(group,"Pass \(i+1) of \(configs.count)",value,text) }
                    }
                    try Task.checkCancellation()
                    let base=formatCommands ? formatted(out.text) : out.text
                    let score=ref.isEmpty ? nil : Score(ref,base,glossary:list)
                    let rawScore=formatCommands && !ref.isEmpty ? Score(ref,out.text,glossary:list) : nil
                    try Task.checkCancellation()
                    let locale = config.engine == .apple ? config.locale : (config.engine == .turbo ? config.language : "multilingual")
                    var report=Report(group:group,clip:clip.id,engine:config.engine,speed:config.speed,load:condition,script:tag,duration:clip.duration,locale:locale,hints:config.hints.count,commands:formatCommands,micSeconds:clip.micSeconds,pauses:clip.pauses,stats:out.stats,score:score,rawScore:rawScore)
                    report.modelBytes=config.location.map{modelBytes($0)}
                    report.glossaryCount=list.count
                    if tag == .voice && ref == Reading.reference {
                        report.openingMatches=Reading.matches(in:out.text)
                    }
                    await self?.save(Trial(raw:out.text,base:base,ref:ref,edited:base,report:report))
                } catch {
                    if Task.isCancelled {break}
                    let message=(error as? Problem)?.errorDescription ?? "Recognition failed. Check the local assets and input format."
                    await self?.fail(config.engine.rawValue+" · "+message)
                }
            }
            await self?.complete(startIndex)
        }
    }
    func advance(_ group:UUID,_ label:String,_ p:Double,_ text:String) {
        guard group==currentRun else{return}
        work=label;fraction=p;preview=text
    }
    func save(_ trial:Trial){trials.append(trial)}
    func fail(_ message:String){failures.append(message)}
    func complete(_ start:Int){
        currentRun=nil;work="";preview="";fraction=0;task=nil
        if trials.count>start {selected=start;page = .review}
        if !failures.isEmpty {error=failures.joined(separator:"\n")}
    }
    func startReview(){editing=true;reviewStart=now()}
    func finishReview(){
        let t=trials[selected], elapsed=now()-reviewStart
        editing=false; work="Scoring corrections";stopPlaying()
        task=Task.detached { [weak self] in
            let n=Score(t.edited,t.base,glossary:[]).formattedEdits
            let count=words(t.edited).count
            let cancelled=Task.isCancelled
            await self?.reviewed(elapsed,n,count,cancelled)
        }
    }
    func reviewed(_ seconds:Double,_ n:Int,_ count:Int,_ cancelled:Bool){
        if !cancelled {
            trials[selected].report.review.seconds=seconds
            trials[selected].report.review.changes=n
            trials[selected].report.review.correctedWords=count
        }
        work="";task=nil
    }
    func export() {
        let panel=NSSavePanel();panel.allowedContentTypes=[.json];panel.nameFieldStringValue="Dictation metrics.json"
        guard panel.runModal() == .OK,let url=panel.url else{return}
        do {
            let writer=JSONEncoder();writer.outputFormatting=[.prettyPrinted,.sortedKeys]
            try writer.encode(trials.map(\.report.summary)).write(to:url,options:.atomic)
        } catch {self.error="Unable to export metrics."}
    }
    func clear(){
        stopPlaying();externalInputs=[:];clip=nil;trials=[];selected=0;selectedGroup=nil;reveal=false;position=0;failures=[]
        changeScript(.voice);otherGlossary="Mrinalini, Bhubaneswar, Kavi";page = .setup
    }
}
