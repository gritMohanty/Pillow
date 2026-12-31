import Cocoa
import AVFoundation
import WebKit
import UniformTypeIdentifiers
import PDFKit

let fm = FileManager.default
let support = fm.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/Pillow")
let testing = CommandLine.arguments.contains("--smoke")
let root = testing ? fm.temporaryDirectory.appendingPathComponent("marg-test-"+UUID().uuidString) : support
let resources = Bundle.main.resourceURL!
let model = support.appendingPathComponent("Models/ozan-dpo200-Q4_K_M.gguf")
let db = root.appendingPathComponent("Library.json")
let socketDir = "/tmp/marg-" + UUID().uuidString

struct Problem: LocalizedError {
    let message: String
    init(_ message:String){self.message=message}
    var errorDescription:String?{message}
}
func privateDir(_ path:String) throws {
    try fm.createDirectory(atPath:path,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
}

class Engine {
    var server: Process?
    private var client: Process?
    private var socket = ""
    let work = DispatchQueue(label:"pillow.local")
    var busy = false
    var ticket = 0
    func stop(){
        ticket += 1
        // Both children are disposable and owned by this engine. The offline
        // server can hang draining an active request on SIGTERM. Close the
        // client and discard the worker without waiting on the main thread.
        for child in [client,server] {
            if let p=child, p.isRunning, p.processIdentifier>0 {
                Darwin.kill(p.processIdentifier,SIGKILL)
            }
        }
        client=nil
        server=nil
        busy=false
        if !socket.isEmpty {try? fm.removeItem(atPath:socket)}
    }
    func start() throws {
        if server?.isRunning == true {return}
        guard fm.fileExists(atPath:model.path) else {throw Problem("Ozan is missing from the Models folder. Writing and saving still work.")}
        try privateDir(socketDir)
        socket=socketDir+"/model-"+String(ticket)+".sock"
        let proc=Process()
        proc.executableURL=resources.appendingPathComponent("runtime/llama-server")
        proc.arguments=["-m",model.path,"--host",socket,"--offline","--no-webui","--log-disable","--parallel","1","-c","8192","--jinja","--reasoning","off","--alias","ozan"]
        proc.standardOutput=FileHandle.nullDevice
        proc.standardError=FileHandle.nullDevice
        proc.environment=["HOME":fm.homeDirectoryForCurrentUser.path,"PATH":"/usr/bin:/bin"]
        try proc.run()
        server=proc
    }
    func generate(_ payload:[String:Any], progress:((String)->Void)?=nil, reply:@escaping (Any?,String?)->Void){
        guard !busy else {reply(nil,"Wait for the current reply to finish.");return}
        do {try start()} catch {reply(nil,error.localizedDescription);return}
        busy=true
        ticket+=1
        let id=ticket, proc=server!, socket=self.socket
        work.async {
            let outcome=Result<String,Error>{
                let bytes=try JSONSerialization.data(withJSONObject:payload)
                for _ in 0..<150 {
                    guard proc.isRunning else { throw Problem("Ozan stopped. Check available memory and try again.") }
                    if !fm.fileExists(atPath:socket){Thread.sleep(forTimeInterval:0.3);continue}
                    let curl=Process(), input=Pipe(), output=Pipe()
                    curl.executableURL=URL(fileURLWithPath:"/usr/bin/curl")
                    curl.arguments=["-q","--no-buffer","--noproxy","*","--unix-socket",socket,"--max-time","180","-s","-H","Content-Type: application/json","--data-binary","@-","http://localhost/v1/chat/completions"]
                    curl.standardInput=input;curl.standardOutput=output
                    // Serialize registration with Stop. A late retry from an
                    // old request must never connect to a replacement server.
                    try DispatchQueue.main.sync {
                        guard id==self.ticket else { throw Problem("Stopped.") }
                        try curl.run()
                        self.client=curl
                    }
                    try input.fileHandleForWriting.write(contentsOf:bytes)
                    try input.fileHandleForWriting.close()
                    // Only the word finder streams. Decode complete SSE lines,
                    // including when an accented letter spans pipe reads.
                    var data=Data(),streamed=""
                    let pipe=output.fileHandleForReading
                    if let progress=progress {
                        var buffer=Data()
                        while true {
                            let chunk=pipe.availableData
                            if chunk.isEmpty {break}
                            buffer.append(chunk)
                            while let newline=buffer.firstIndex(of:10) {
                                let line=Data(buffer[..<newline])
                                buffer.removeSubrange(...newline)
                                guard line.starts(with:Data("data:".utf8)) else {
                                    data.append(line);continue
                                }
                                guard let event=try? JSONSerialization.jsonObject(with:Data(line.dropFirst(5))) as? [String:Any],
                                      let first=(event["choices"] as? [[String:Any]])?.first,
                                      let delta=first["delta"] as? [String:Any],
                                      let token=delta["content"] as? String else {continue}
                                streamed+=token
                                if token.contains("}") {
                                    let snapshot=streamed
                                    DispatchQueue.main.async {
                                        if id==self.ticket {progress(snapshot)}
                                    }
                                }
                            }
                        }
                        data.append(buffer)
                    } else {
                        data=pipe.readDataToEndOfFile()
                    }
                    curl.waitUntilExit()
                    if !streamed.isEmpty {return streamed}
                    if curl.terminationStatus == 7 {Thread.sleep(forTimeInterval:0.3);continue}
                    guard let obj=try? JSONSerialization.jsonObject(with:data) as? [String:Any] else {throw Problem("Ozan didn’t respond. Try a shorter passage.")}
                    if let err=obj["error"] as? [String:Any] {
                        if err["code"] as? Int == 503 {Thread.sleep(forTimeInterval:0.35);continue}
                        throw Problem("Ozan couldn’t process this context. Try a smaller selection or clear the conversation.")
                    }
                    if let first=(obj["choices"] as? [[String:Any]])?.first, let msg=first["message"] as? [String:Any],let answer=msg["content"] as? String, !answer.isEmpty {
                        if first["finish_reason"] as? String == "length" {throw Problem("Reply cut short. Ask a narrower question.")}
                        return answer
                    }
                    throw Problem("No reply from Ozan. Please retry.")
                }
                throw Problem("Ozan took too long to load. Try again.")
            }
            DispatchQueue.main.async {
                guard id==self.ticket else {reply(nil,"Stopped.");return}
                self.client=nil
                self.busy=false
                switch outcome {
                case .success(let answer):reply(answer,nil)
                case .failure(let error):reply(nil,error.localizedDescription)
                }
                DispatchQueue.main.asyncAfter(deadline:.now()+600) {
                    if id==self.ticket && !self.busy {self.stop()}
                }
            }
        }
    }
}

class App: NSObject,NSApplicationDelegate,WKScriptMessageHandlerWithReply,WKNavigationDelegate,NSWindowDelegate,AVSpeechSynthesizerDelegate {
    let reader=AVSpeechSynthesizer()
    var sentence:AVSpeechUtterance?
    func speechSynthesizer(_ synthesizer:AVSpeechSynthesizer,didFinish utterance:AVSpeechUtterance){
        guard utterance === sentence else{return}
        sentence=nil
        web.evaluateJavaScript("nextSentence()")
    }
    func stopReading(){
        sentence=nil
        reader.stopSpeaking(at:.immediate)
    }
    var voice:VoiceSession?
    func applicationDidResignActive(_ note:Notification) {voice?.lostFocus()}
    func windowDidMiniaturize(_ notification: Notification) {voice?.stop()}
    func openVoiceSettings() throws {
        let workspace = NSWorkspace.shared
        guard let url = workspace.urlForApplication(withBundleIdentifier:PillowVoice.labID),
              Bundle(url:url)?.bundleIdentifier == PillowVoice.labID else {
            throw Problem("Build and open Pillow Dictation Lab once to adjust dictation settings.")
        }
        let config = NSWorkspace.OpenConfiguration()
        config.arguments = ["--dictation-settings"]
        // A pre-upgrade lab may still hold the author's only copy of a take.
        // Open the new version alongside it without ending the old session.
        let running = NSRunningApplication.runningApplications(withBundleIdentifier:PillowVoice.labID)
        if !running.isEmpty, let binary = Bundle(url:url)?.executableURL,
           let built = try? binary.resourceValues(forKeys:[.contentModificationDateKey]).contentModificationDate,
           running.allSatisfy({ ($0.launchDate ?? .distantFuture) < built }) {
            config.createsNewApplicationInstance = true
        }
        workspace.openApplication(at:url,configuration:config) { _, error in
            DispatchQueue.main.async {
                if let error {NSAlert(error:error).runModal();return}
                DistributedNotificationCenter.default().postNotificationName(PillowVoice.showSettings,object:nil,userInfo:nil,deliverImmediately:true)
            }
        }
    }
    func beginVoice(id:String,title:String) throws {
        guard voice == nil, !testing, loaded, !terminating, NSApp.isActive else {throw Problem("Dictation isn’t available right now.")}
        stopReading()
        let session = VoiceSession(id:id) { [weak self] kind,text in
            guard let self, self.voice?.id == id else {return}
            self.web.callAsyncJavaScript("window.dictationEvent(id,kind,text)",arguments:["id":id,"kind":kind,"text":text],in:nil,in:.page) { result in
                if case .failure = result, self.voice?.id == id {self.voice?.abort(); self.voice=nil}
            }
            if kind == "end" {self.voice=nil}
        }
        voice = session
        session.start(title:title)
    }
    let engine=Engine()
    var win:NSWindow!
    var web:WKWebView!
    var loaded=false, backed=false, terminating=false
    var lastBackup=Date.distantPast
    var lock:Int32 = -1
    func applicationDidFinishLaunching(_ notification:Notification){
        do {
            try privateDir(root.path)
            lock = Darwin.open(root.appendingPathComponent(".lock").path,O_RDWR|O_CREAT,0o600)
            if lock<0 || flock(lock,LOCK_EX|LOCK_NB) != 0 {throw Problem("Library already in use. Open the existing Pillow window.")}
        }catch{NSAlert(error:error).runModal();NSApp.terminate(nil);return}
        buildMenu()
        let prefs=WKWebViewConfiguration()
        prefs.websiteDataStore = .nonPersistent()
        if testing {prefs.preferences.inactiveSchedulingPolicy = .none}
        prefs.writingToolsBehavior = .none
        prefs.userContentController.addScriptMessageHandler(self,contentWorld:.page,name:"native")
        web=WKWebView(frame:.zero,configuration:prefs)
        web.navigationDelegate=self
        web.allowsLinkPreview=false
        win=NSWindow(contentRect:NSRect(x:0,y:0,width:1180,height:775),styleMask:[.titled,.resizable,.miniaturizable,.closable,.fullSizeContentView],backing:.buffered,defer:false)
        win.title="Pillow";win.titleVisibility = .hidden;win.titlebarAppearsTransparent=true
        win.isMovableByWindowBackground=false
        win.isReleasedWhenClosed=false
        win.minSize=NSSize(width:740,height:490)
        win.delegate=self
        win.contentView=web
        win.center()
        if !testing {win.setFrameAutosaveName("Pillow")}
        if !testing {win.makeKeyAndOrderFront(nil);NSApp.activate(ignoringOtherApps:true)}
        let url=resources.appendingPathComponent("index.html")
        web.loadFileURL(url,allowingReadAccessTo:resources)
    }
    func webView(_ webView:WKWebView,decidePolicyFor action:WKNavigationAction,decisionHandler:@escaping(WKNavigationActionPolicy)->Void){
        if testing {NSLog("nav %@",action.request.url?.path ?? "-")}
        decisionHandler(action.request.url?.path == resources.appendingPathComponent("index.html").path && action.navigationType == .other ? .allow : .cancel)
    }
    func webView(_ webView:WKWebView,didFinish navigation:WKNavigation!){
        if testing {
            if let tests=try? String(contentsOf:resources.appendingPathComponent("check.js"),encoding:.utf8){web.evaluateJavaScript((CommandLine.arguments.contains("--notebook") ? "window.notebookQA=true;" : CommandLine.arguments.contains("--literary") ? "window.literaryQA=true;" : CommandLine.arguments.contains("--editor") ? "window.editorQA=true;" : "") + tests)}
            web.evaluateJavaScript("typeof smoke === 'function' ? (smoke(),void 0) : window.webkit.messageHandlers.native.postMessage({action:'test',value:'Missing test bundle'})"){_,e in if let e=e {NSLog("JS error %@",String(describing:e))}}}
    }
    func webViewWebContentProcessDidTerminate(_ webView:WKWebView){
        voice?.abort();voice=nil
        engine.stop();stopReading();loaded=false
        webView.reload()
    }
    func windowShouldClose(_ sender:NSWindow)->Bool {NSApp.terminate(nil);return false}
    func applicationShouldTerminate(_ sender:NSApplication)->NSApplication.TerminateReply{
        if !loaded || testing {return .terminateNow}
        if let voice {
            voice.stop()
            web.evaluateJavaScript("toast('Finishing dictation. Quit again after the last phrase appears.')")
            return .terminateCancel
        }
        if terminating {return .terminateLater}
        terminating=true
        web.evaluateJavaScript("capturePosition();window.unfinishedVoice() ? false : JSON.stringify(state)") {val,err in
            if val is Bool {
                self.terminating=false
                self.web.evaluateJavaScript("toast('Insert or discard the remaining dictation before quitting.')")
                sender.reply(toApplicationShouldTerminate:false)
                return
            }
            do{
                guard let s=val as? String else {throw Problem("Cannot read the editor.")}
                try self.save(s)
                sender.reply(toApplicationShouldTerminate:true)
            }catch{
                self.terminating=false
                let a=NSAlert(error:error)
                a.informativeText="Could not save. Stay open to export a copy."
                a.addButton(withTitle:"Stay Open");a.addButton(withTitle:"Quit Anyway")
                sender.reply(toApplicationShouldTerminate:a.runModal() == .alertSecondButtonReturn)
            }
        }
        return .terminateLater
    }
    func applicationWillTerminate(_ n:Notification){
        voice?.abort();stopReading();engine.stop()
        try? fm.removeItem(atPath:socketDir)
        if testing {try? fm.removeItem(at:root)}
    }
    func save(_ s:String)throws{
        let data=Data(s.utf8)
        guard let obj=try JSONSerialization.jsonObject(with:data) as? [String:Any],obj["version"] as? Int == 1,let books=obj["books"] as? [Any],!books.isEmpty else {throw Problem("Invalid library. Nothing overwritten.")}
        if fm.fileExists(atPath:db.path) && (!backed || Date().timeIntervalSince(lastBackup)>900){
            let dir=root.appendingPathComponent("Backups")
            try privateDir(dir.path)
            let dest=dir.appendingPathComponent("Library-\(Int(Date().timeIntervalSince1970)).json")
            if !fm.fileExists(atPath:dest.path){try fm.copyItem(at:db,to:dest)}
            backed=true;lastBackup=Date()
            let files=try fm.contentsOfDirectory(atPath:dir.path).filter{$0.hasPrefix("Library-") && $0.hasSuffix(".json")}.sorted()
            for file in files.dropLast(15) {try? fm.removeItem(at:dir.appendingPathComponent(file))}
        }
        try data.write(to:db,options:.atomic)
    }
    func userContentController(_ controller:WKUserContentController,didReceive message:WKScriptMessage,replyHandler reply:@escaping(Any?,String?)->Void){
        guard message.frameInfo.isMainFrame, let args=message.body as? [String:Any],let action=args["action"] as? String else{reply(nil,"Invalid request");return}
        if testing {NSLog("action %@",action)}
        let value=args["value"] as? String ?? ""
        do{
            switch action {
            case "load":
                let data=fm.fileExists(atPath:db.path) ? try String(contentsOf:db,encoding:.utf8) : ""
                reply(data,nil);return
            case "boundary":
                // WebKit may register two replacements in the same event.
                // Keep the automatic outer group balanced for AppKit.
                if let m=web.undoManager, m.groupsByEvent, m.groupingLevel==1,
                   !m.isUndoing, !m.isRedoing, m.canUndo {
                    m.endUndoGrouping()
                    m.beginUndoGrouping()
                }
            case "ready": loaded=true
            case "save":guard loaded else {throw Problem("Library unavailable")};try save(value)
            case "ask":
                guard let payload=args["value"] as? [String:Any] else {throw Problem("Invalid request")}
                if let lookup=args["lookup"] as? Int,lookup>0 {
                    engine.generate(payload,progress:{ [weak self] text in
                        self?.web.callAsyncJavaScript("window.wordProgress(n, text)",arguments:["n":lookup,"text":text],in:nil,in:.page,completionHandler:nil)
                    },reply:reply)
                }else{engine.generate(payload,reply:reply)}
                return
            case "stop":engine.stop()
            case "dictate":
                guard let request=args["value"] as? [String:String],let id=request["id"],let title=request["title"] else {throw Problem("Invalid dictation request.")}
                try beginVoice(id:id,title:title)
            case "dictateStop":
                if voice?.id == value {voice?.stop()}
            case "dictateSettings":
                try openVoiceSettings()
            case "speak":
                guard voice == nil else {throw Problem("Stop dictation before reading aloud.")}
                stopReading()
                guard let voice=AVSpeechSynthesisVoice(language:AVSpeechSynthesisVoice.currentLanguageCode()) ?? AVSpeechSynthesisVoice(language:"en-US") else {throw Problem("Install a system voice in Accessibility settings.")}
                reader.delegate=self
                let line=AVSpeechUtterance(string:value)
                line.voice=voice
                line.rate=AVSpeechUtteranceDefaultSpeechRate * min(1.6,max(0.6,(args["speed"] as? NSNumber)?.floatValue ?? 1))
                if testing {line.volume=0}
                sentence=line
                reader.speak(line)
            case "pauseReading":reader.pauseSpeaking(at:.immediate)
            case "resumeReading":reader.continueSpeaking()
            case "stopReading":stopReading()
            case "zen":
                for t:NSWindow.ButtonType in [.closeButton,.miniaturizeButton,.zoomButton] {win.standardWindowButton(t)?.isHidden = value=="on"}
            case "drag": if let e=NSApp.currentEvent,e.type == .leftMouseDown {win.performDrag(with:e)}
            case "copy": NSPasteboard.general.clearContents();NSPasteboard.general.setString(value,forType:.string)
            case "files":NSWorkspace.shared.open(root)
            case "import":
                let p=NSOpenPanel()
                p.allowedContentTypes=[.plainText,.rtf,.pdf,UTType(filenameExtension:"md")!]
                guard p.runModal() == .OK, let u=p.url else {reply(false,nil);return}
                let txt:String
                switch u.pathExtension.lowercased(){
                case "pdf":txt=PDFDocument(url:u)?.string ?? ""
                case "rtf":txt=try NSAttributedString(url:u,options:[:],documentAttributes:nil).string
                default:txt=try String(contentsOf:u,encoding:.utf8)
                }
                if txt.isEmpty {throw Problem("No readable text in this file.")}
                reply(["name":u.deletingPathExtension().lastPathComponent,"text":txt],nil);return
            case "export":
                let p=NSSavePanel()
                p.allowedContentTypes=[.plainText]
                p.nameFieldStringValue="Manuscript.txt"
                if p.runModal() == .OK,let u=p.url{try value.write(to:u,atomically:true,encoding:.utf8)}
            case "spotify":
                if testing {break}
                if value=="open" {NSWorkspace.shared.open(URL(string:"spotify:")!)}
                else if value.range(of:"^[A-Za-z0-9]{22}$",options:.regularExpression) != nil {
                    NSWorkspace.shared.open(URL(string:"spotify:playlist:"+value)!)
                }else if ["playpause","previous track","next track"].contains(value){
                    var err:NSDictionary?
                    NSAppleScript(source:"tell application id \"com.spotify.client\" to "+value)?.executeAndReturnError(&err)
                    if err != nil {throw Problem("Allow Spotify control in System Settings → Privacy & Security → Automation.")}
                }
            case "preview" where testing:
                web.takeSnapshot(with:nil){image,error in
                    guard let tiff=image?.tiffRepresentation,let rep=NSBitmapImageRep(data:tiff), let data=rep.representation(using:.png,properties:[:]) else {reply(nil,"snapshot");return}
                    let target=root.appendingPathComponent(value == "main" ? "preview.png":value == "history" ? "history.png":"review.png")
                    try? data.write(to:target)
                    if CommandLine.arguments.contains("--notebook"){NSLog("Notebook preview %@",target.path)}
                    reply(true,nil)
                }
                return
            case "test" where testing:
                print(value)
                fflush(stdout)
                NSApp.terminate(nil)
            default:throw Problem("Unknown command")
            }
            reply(true,nil)
        }catch{reply(nil,error.localizedDescription)}
    }
    @objc func command(_ sender:NSMenuItem){
        guard loaded,let key=sender.representedObject as? String else{return}
        if key=="manual" {NSWorkspace.shared.open(resources.appendingPathComponent("Guide.txt"));return}
        web.evaluateJavaScript("command('\(key)');void 0")
    }
    func buildMenu(){
        let bar=NSMenu()
        func menu(_ name:String)->NSMenu{
            let m=NSMenu(title:name)
            let item=NSMenuItem();item.submenu=m;bar.addItem(item);return m
        }
        func cmd(_ m:NSMenu,_ label:String,_ key:String,_ action:String,_ shift:Bool=false){
            let item=m.addItem(withTitle:label,action:#selector(command(_:)),keyEquivalent:key)
            item.target=self;item.representedObject=action
            if shift{item.keyEquivalentModifierMask=[.command,.shift]}
        }
        let app=menu("Pillow")
        app.addItem(withTitle:"About Pillow",action:#selector(NSApplication.orderFrontStandardAboutPanel(_:)),keyEquivalent:"")
        cmd(app,"Open Local Library Folder","","files")
        app.addItem(withTitle:"Hide Pillow",action:#selector(NSApplication.hide(_:)),keyEquivalent:"h")
        app.addItem(withTitle:"Quit Pillow",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        let file=menu("File")
        cmd(file,"New Scene","n","scene");cmd(file,"New Chapter","n","chapter",true)
        cmd(file,"New Manuscript","","book");cmd(file,"Import a Copy…","o","import")
        cmd(file,"Export Manuscript…","e","export",true)
        cmd(file,"Save Snapshot","s","snapshot");cmd(file,"Scene History","","history")
        file.addItem(withTitle:"Close",action:#selector(NSWindow.performClose(_:)),keyEquivalent:"w")
        let edit=menu("Edit")
        for (label,action,k) in [("Undo","undo:","z"),("Redo","redo:","Z"),("Cut","cut:","x"),("Copy","copy:","c"),("Paste","paste:","v"),("Select All","selectAll:","a")] {
            edit.addItem(withTitle:label,action:Selector(action),keyEquivalent:k)
        }
        cmd(edit,"Find in Manuscript","f","find")
        cmd(edit,"Split Scene at Cursor","","split")
        let view=menu("View")
        cmd(view,"Commands","k","commands");cmd(view,"Manuscripts","1","outline")
        cmd(view,"Zen","f","zen",true);cmd(view,"Music","m","music",true)
        cmd(view,"Words","","stats");cmd(view,"Notebook","2","notes")
        cmd(view,"Larger Type","=","larger");cmd(view,"Smaller Type","-","smaller")
        cmd(view,"Appearance","","theme")
        view.addItem(withTitle:"Enter Full Screen",action:#selector(NSWindow.toggleFullScreen(_:)),keyEquivalent:"f").keyEquivalentModifierMask=[.control,.command]
        let flow=menu("Writing")
        cmd(flow,"Start / Stop Dictation","i","dictate",true)
        cmd(flow,"Dictation Settings…","","dictateSettings")
        flow.addItem(.separator())
        cmd(flow,"Find the Right Word…","j","wordFinder",true)
        cmd(flow,"Read Aloud / Pause","r","readToggle")
        cmd(flow,"Stop Reading","r","readStop",true)
        cmd(flow,"Loose Ends","t","loose",true)
        cmd(flow,"Revision Lens","d","lens",true)
        cmd(flow,"Stylebook","b","stylebook",true)
        cmd(flow,"Quiet Mode…","l","liveSettings",true)
        cmd(flow,"Review Session…","u","reviewSession",true)
        cmd(flow,"Check Current Passage","","finishSession")
        flow.addItem(.separator())
        cmd(flow,"Literary fingerprint…","","fingerprint")
        cmd(flow,"Continuity keeper…","","continuity")
        cmd(flow,"Echo finder…","","echoes")
        cmd(flow,"Reader’s perspective…","","reader")
        let editorMenu=menu("Ozan")
        cmd(editorMenu,"Ask Ozan","j","ask");cmd(editorMenu,"Review","\r","review");cmd(editorMenu,"Memory","","memory")
        cmd(editorMenu,"Live Suggestions…","","liveSettings")
        cmd(editorMenu,"Unload Ozan","","unload")
        let help=menu("Help")
        cmd(help,"Pillow Guide","","manual")
        NSApp.mainMenu=bar
    }
}
signal(SIGPIPE,SIG_IGN)
let app=NSApplication.shared
let delegate=App()
app.setActivationPolicy(testing ? .accessory : .regular)
app.delegate=delegate
app.run()
