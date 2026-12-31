import AppKit
import SwiftUI
import Bench
import FluidAudio
import AVFoundation
import Speech

@MainActor final class Application:NSObject,NSApplicationDelegate,NSWindowDelegate {
    let state=LabState()
    var window:NSWindow!
    let check=CommandLine.arguments.contains("--check-lab")
    func applicationDidFinishLaunching(_ notification:Notification) {
        AppLogger.minimumLevel = .fault
        AppLogger.mirrorsToConsole = false
        let bar=NSMenu()
        func menu(_ name:String,_ commands:[(String,String,String)]) {
            let m=NSMenu(title:name)
            let top=NSMenuItem();bar.addItem(top);top.submenu=m
            for (title,selector,key) in commands {
                m.addItem(withTitle:title,action:Selector(selector),keyEquivalent:key)
            }
        }
        menu("Dictation Lab",[("About Dictation Lab","orderFrontStandardAboutPanel:",""),("Hide Dictation Lab","hide:","h"),("Quit Dictation Lab","terminate:","q")])
        menu("Edit",[("Undo","undo:","z"),("Redo","redo:","Z"),("Cut","cut:","x"),("Copy","copy:","c"),("Paste","paste:","v"),("Select All","selectAll:","a")])
        menu("Window",[("Minimize","performMiniaturize:","m"),("Close","performClose:","w")])
        NSApp.mainMenu=bar
        if CommandLine.arguments.contains("--dictation-settings") { state.page = .dictation }
        DistributedNotificationCenter.default().addObserver(self,selector:#selector(openSettings(_:)),name:PillowVoice.showSettings,object:nil)
        let view=NSHostingView(rootView:LabView(s:state))
        window=NSWindow(contentRect:NSRect(x:0,y:0,width:1070,height:790),styleMask:[.titled,.closable,.miniaturizable,.resizable],backing:.buffered,defer:false)
        window.title="Pillow Dictation Lab"
        window.isReleasedWhenClosed=false;window.isRestorable=false;window.delegate=self
        window.contentView=view;window.center()
        if check { Task {await verify(view)} }
        else {window.makeKeyAndOrderFront(nil);NSApp.activate(ignoringOtherApps:true)}
    }
    @objc func openSettings(_ note: Notification) {
        if !state.locked {state.stopPlaying();state.page = .dictation}
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps:true)
    }
    func windowShouldClose(_ sender:NSWindow)->Bool {NSApp.terminate(nil);return false}
    func applicationShouldTerminate(_ sender:NSApplication)->NSApplication.TerminateReply {
        if check {return .terminateNow}
        if state.pillowSettings.saved != state.pillowSettings.draft {
            let alert=NSAlert()
            alert.messageText="Discard unsaved Pillow dictation settings?"
            alert.addButton(withTitle:"Keep editing");alert.addButton(withTitle:"Discard")
            if alert.runModal() != .alertSecondButtonReturn {return .terminateCancel}
        }
        if state.clip != nil || state.locked || !state.trials.isEmpty {
            let alert=NSAlert();alert.messageText="End this session?"
            alert.informativeText="Quitting releases the in-memory audio, transcripts and measurements."
            alert.addButton(withTitle:"Keep open");alert.addButton(withTitle:"Quit")
            if alert.runModal() != .alertSecondButtonReturn {return .terminateCancel}
        }
        state.task?.cancel();state.stopPlaying();_ = state.capture?.stop()
        return .terminateNow
    }
    // Input is the fixed synthetic fixture from Setup/verify.py, never the mic.
    func checkRecognition() async throws {
        let bytes=FileHandle.standardInput.readDataToEndOfFile()
        guard bytes.count >= rate*4,bytes.count<=30*rate*4,bytes.count%4==0 else {
            throw Problem("Expected 1–30 seconds of 16 kHz float PCM.")
        }
        let samples=bytes.withUnsafeBytes {Array($0.bindMemory(to:Float.self))}
        guard samples.allSatisfy({$0.isFinite && abs($0)<=1.01}) else {throw Problem("Invalid fixture samples.")}
        state.clip=Clip(samples)
        state.reference="The river was quiet. The blue boat came back after sunset."
        state.glossary=""
        state.speed=CommandLine.arguments.contains("--paced") ? .realtime : .batch
        print("Selected:",state.engines.map(\.rawValue),"locale:",state.locale,"fixture seconds:",Double(samples.count)/Double(rate))
        let required = Set(state.engines)
        guard !required.isEmpty else {throw Problem("Set up at least one speech engine before verification.")}
        if !CommandLine.arguments.contains("--available") {
            guard required == Set(Engine.allCases),state.locale.replacingOccurrences(of:"-",with:"_")=="en_IN"
            else {throw Problem("Full verification requires all three engines and en_IN. Use --available to test only ready engines.")}
        }
        state.run()
        await state.task?.value
        var passed=Set<Engine>()
        let expected=words(state.reference)
        for trial in state.trials {
            let r=trial.report
            let recognized=words(trial.raw)
            let anchors=["river","quiet","boat","sunset"]
            let hits=anchors.filter{recognized.contains($0)}.count
            // Keep scoring strict. Report spacing separately from missing audio.
            let sameLetters = recognized.joined() == expected.joined()
            let lexical = recognized == expected ? "exact" : (sameLetters ? "word boundary error" : "word mismatch")
            print(r.engine.rawValue, "lexical check:",lexical)
            print(r.engine.rawValue, r.locale, r.speed.rawValue, "words:",recognized.count,"anchors:",hits,"WER:",r.score?.wer ?? -1,"updates:",r.stats.updates,"load:",r.stats.loadSeconds,"replay:",r.stats.replaySeconds)
            if sameLetters, r.score != nil,
               r.speed == .batch || (r.stats.firstText != nil && r.stats.updates>1) {
                passed.insert(r.engine)
            }
        }
        for failure in state.failures {print(failure)}
        guard passed == required, state.trials.count == required.count, Set(state.trials.map(\.report.clip)).count==1,
              state.page == .review else {throw Problem("Speech verification incomplete.")}
        _ = try JSONEncoder().encode(state.trials.map(\.report.summary))
        print("All selected engines returned the full letter sequence and produced scorecards.")
    }
    // Synthetic self-test only. No microphone or user files are accessed.
    func verify(_ view:NSView) async {
        do {
            if CommandLine.arguments.contains("--reserve-en-IN") {
                let locale=Locale(identifier:"en_IN")
                if !(await AssetInventory.reservedLocales).contains(where:{$0.identifier == locale.identifier}) {
                    _ = try await AssetInventory.reserve(locale:locale)
                }
                print("Lab en_IN inventory:",await AssetInventory.status(forModules:[appleModule(locale)]))
            }
            await state.scan()
            if CommandLine.arguments.contains("--verify-models") {
                try await checkRecognition()
            }
            let pcm=[Float](repeating:0,count:rate)
            let converted=try Convert(canonical)
            let a=try converted.apply(buffer(pcm[...]))
            let b=try converted.apply(nil)
            guard Int(a.frameLength+b.frameLength)==rate else {throw Problem("Converter length mismatch")}
            let source=AVAudioFormat(standardFormatWithSampleRate:48000,channels:1)!
            let resample=try Convert(source)
            let high=AVAudioPCMBuffer(pcmFormat:source,frameCapacity:48000)!
            high.frameLength=48000
            high.floatChannelData![0].initialize(repeating:0,count:48000)
            let main=try resample.apply(high),tail=try resample.apply(nil)
            guard abs(Int(main.frameLength+tail.frameLength)-rate)<4 else {throw Problem("48 kHz conversion failed")}
            let native=AVAudioFormat(commonFormat:.pcmFormatInt16,sampleRate:16000,channels:1,interleaved:false)!
            let applePCM=try Convert(canonical,native)
            guard try applePCM.apply(a).frameLength>0 else {throw Problem("Int16 conversion failed")}
            for engine in [Engine.ultra,.turbo] {
                let cfg=Setup(engine:engine,location:Bundle.main.bundleURL.appendingPathComponent("missing-model"),locale:"",language:"en",hints:[],speed:.batch)
                var rejected=false
                do {_ = try await runEngine(cfg,pcm:pcm,onset:nil){_,_ in}} catch {rejected=true}
                guard rejected else {throw Problem("Missing model accepted")}
            }
            let c=Clip(pcm)
            if CommandLine.arguments.contains("--apple-silence") {
                guard !state.locale.isEmpty else {throw Problem("Apple on-device assets are not ready.")}
                let cfg=Setup(engine:.apple,location:nil,locale:state.locale,language:"en",hints:[],speed:.batch)
                let result=try await runEngine(cfg,pcm:pcm,onset:nil){_,_ in}
                print("Apple silence completed. Characters:",result.text.count)
            }
            if CommandLine.arguments.contains("--snapshot") {
                if CommandLine.arguments.contains("--engines"){state.page = .models}
                if CommandLine.arguments.contains("--review") || CommandLine.arguments.contains("--scores"){
                    state.clip=c
                    let group=UUID()
                    for e in Engine.allCases {
                        let text="The last bus had gone."
                        let report=Report(group:group,clip:c.id,engine:e,speed:.batch,load:.unknown,script:.prose,duration:c.duration,locale:"en",hints:0,commands:false,micSeconds:nil,pauses:c.pauses,stats:Trace(),score:Score(text,text,glossary:[]),rawScore:nil)
                        state.save(Trial(raw:text,base:text,ref:text,edited:text,report:report))
                    }
                    state.page = CommandLine.arguments.contains("--review") ? .review : .scores
                    let payload=try JSONEncoder().encode(state.trials.map(\.report.summary))
                    guard !String(decoding:payload,as:UTF8.self).contains("last bus") else {throw Problem("Export included text")}
                }
                window.setFrameOrigin(NSPoint(x:-5000,y:0));window.orderBack(nil)
                try await Task.sleep(for:.milliseconds(550))
                view.layoutSubtreeIfNeeded()
                guard let rep=view.bitmapImageRepForCachingDisplay(in:view.bounds) else {throw Problem("Cannot render")}
                view.cacheDisplay(in:view.bounds,to:rep)
                guard let bytes=rep.representation(using:.png,properties:[:]) else {throw Problem("Cannot encode")}
                FileHandle.standardOutput.write(bytes)
            } else {
                print("Audio conversion and offline missing-model checks passed. Ready Apple locales:",state.appleLocales.joined(separator:", "))
            }
            NSApp.terminate(nil)
        } catch {
            FileHandle.standardError.write(Data(("Check failed: "+error.localizedDescription+"\n").utf8))
            exit(1)
        }
    }
}
@main struct Entry { @MainActor static func main() {
let app=NSApplication.shared
let delegate=Application()
app.setActivationPolicy(delegate.check ? .accessory : .regular)
app.delegate=delegate
withExtendedLifetime(delegate){app.run()}
}}
