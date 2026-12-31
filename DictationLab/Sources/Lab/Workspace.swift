import SwiftUI
import Bench

let pine = Color(red:0.13,green:0.49,blue:0.43)
func clock(_ t:Double)->String {String(format:"%02d:%02d",Int(t)/60,Int(t)%60)}
func num(_ n:Double?,_ suffix:String="",_ places:Int=1)->String {
    guard let n, n.isFinite else {return "—"}
    return String(format:"%.*f",places,n)+suffix
}
func label(_ s:String)->some View {
    Text(s.uppercased()).font(.system(size:10,weight:.semibold)).tracking(1.25).foregroundStyle(.secondary)
}
struct Card<Content:View>:View {
    @ViewBuilder var content:()->Content
    var body:some View {
        VStack(alignment:.leading,spacing:13,content:content)
          .padding(18).frame(maxWidth:.infinity,alignment:.leading)
          .background(Color(nsColor:.textBackgroundColor),in:RoundedRectangle(cornerRadius:15))
          .overlay(RoundedRectangle(cornerRadius:15).stroke(.primary.opacity(0.085)))
    }
}
struct LabView:View {
    @ObservedObject var s:LabState
    var body:some View {
        HStack(spacing:0){
            VStack(alignment:.leading,spacing:5){
                HStack(spacing:10){
                    Image(systemName:"waveform").font(.title2.weight(.medium)).frame(width:36,height:36)
                        .foregroundStyle(.white).background(pine.gradient,in:RoundedRectangle(cornerRadius:11))
                    VStack(alignment:.leading,spacing:1){
                        Text("Pillow").font(.system(size:21,weight:.medium,design:.serif))
                        Text("Dictation Lab").foregroundStyle(.secondary).font(.callout)
                    }
                }.padding(.leading,8).padding(.vertical,22)
                ForEach(Page.allCases,id:\.self){p in
                    let on = s.page == p
                    Button {
                        s.stopPlaying();s.page=p
                    } label:{
                        HStack(spacing:11){
                            Image(systemName:p.icon).frame(width:18).foregroundStyle(on ? pine : .secondary)
                            Text(p.rawValue).fontWeight(on ? .semibold : .regular)
                            Spacer()
                            if p == .review && !s.trials.isEmpty {Text("\(s.trials.count)").font(.caption)}
                        }.padding(.horizontal,12).frame(height:36)
                         .background(on ? pine.opacity(0.13) : .clear,in:RoundedRectangle(cornerRadius:9))
                         .contentShape(Rectangle())
                    }.buttonStyle(.plain).disabled(s.locked)
                }
                Spacer()
                VStack(alignment:.leading,spacing:12){
                    label("Selected engines")
                    ForEach(Engine.allCases){e in
                        HStack(spacing:8){
                            Circle().fill(s.engines.contains(e) ? pine : .secondary.opacity(0.4)).frame(width:7,height:7)
                            Text(e.rawValue).font(.callout)
                        }.foregroundStyle(s.engines.contains(e) ? .primary : .secondary)
                    }
                    Divider().padding(.vertical,4)
                    Label("Local only",systemImage:"lock").fontWeight(.medium)
                    Text("Takes and transcripts stay in memory until you clear them or quit.").font(.caption).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
                    Button("Clear session…"){s.clearing=true}.buttonStyle(.link).disabled(s.locked)
                }.padding(.horizontal,10).padding(.bottom,20)
            }.padding(.horizontal,14).frame(width:208).background(.regularMaterial)
            Divider()
            VStack(alignment:.leading,spacing:0){
                HStack {
                    Text(s.page.rawValue).font(.system(size:29,weight:.medium,design:.serif))
                    Spacer()
                    if !s.trials.isEmpty && !s.locked {
                        Button(s.reveal ? "Hide names":"Reveal engines"){s.reveal.toggle()}
                        Button("Export metrics…"){s.export()}.help("JSON with engine names and measurements only")
                    }
                }.padding(.bottom,18)
                if s.page == .setup && s.script == .voice {
                    ReadingView(s:s)
                } else {
                    ScrollView {
                    VStack(alignment:.leading,spacing:16){
                        switch s.page {
                        case .setup: Experiment(s:s)
                        case .models: EngineView(s:s)
                        case .dictation: PillowSettingsView(model:s.pillowSettings)
                        case .review,.scores:
                            if s.trials.isEmpty {
                                ContentUnavailableView("No passes yet",systemImage:s.page.icon,description:Text("Choose an engine and run an experiment to compare transcripts.")).frame(minHeight:400)
                            } else if s.page == .review {ReviewView(s:s)}
                            else {ResultsView(s:s)}
                        }
                    }.padding(1).frame(maxWidth:.infinity,alignment:.leading)
                }.id(s.page).scrollIndicators(.hidden)
                }
            }.padding(.horizontal,30).padding(.top,24).padding(.bottom,16)
        }.frame(minWidth:960,minHeight:690)
        .background(Color(nsColor:.windowBackgroundColor)).tint(pine)
        .task{await s.scan()}
        .alert("Dictation Lab",isPresented:Binding(get:{!s.error.isEmpty},set:{if !$0 {s.error=""}})){
            Button("OK"){s.error=""}
        } message:{Text(s.error)}
        .alert("Clear this session?",isPresented:$s.clearing){
            Button("Cancel",role:.cancel){}
            Button("Clear",role:.destructive){s.clear()}
        } message:{Text("This releases the recording and removes all results, corrections and custom text. Source files are untouched.")}
    }
}
struct AudioStrip:View {
    @ObservedObject var s:LabState
    var body:some View {
        if let clip=s.clip {
            HStack(spacing:12){
                Button{ s.togglePlayback() }label:{
                    Image(systemName:s.playing ? "pause.fill":"play.fill").frame(width:23,height:26)
                }.accessibilityLabel(s.playing ? "Pause audio":"Play audio")
                GeometryReader{g in
                    Canvas {ctx,size in
                        let w=size.width/CGFloat(clip.bars.count)
                        for (i,value) in clip.bars.enumerated(){
                            let x=CGFloat(i)*w, h=max(2,size.height*CGFloat(value))
                            ctx.fill(Path(roundedRect:CGRect(x:x,y:(size.height-h)/2,width:max(1,w-1),height:h),cornerRadius:1),with:.color(x <= size.width*s.position/clip.duration ? pine : .secondary.opacity(0.46)))
                        }
                    }.contentShape(Rectangle()).gesture(DragGesture(minimumDistance:0).onChanged {v in
                        s.stopPlaying();s.position=min(1,max(0,v.location.x/g.size.width))*clip.duration
                    })
                }.frame(height:35)
                Text(clock(s.position)+" / "+clock(clip.duration)).monospacedDigit().font(.callout)
                Button("Restart"){s.stopPlaying();s.position=0}.buttonStyle(.link)
            }.disabled(s.busy || s.recording)
        }
    }
}
struct Experiment:View {
    @ObservedObject var s:LabState
    var body:some View {
        Card {
            HStack{
                label("Audio source")
                Spacer()
                if s.recording {
                    Circle().fill(.red).frame(width:9,height:9)
                    Text("Recording   "+clock(s.captured)).monospacedDigit()
                    Button("Stop recording"){s.stopRecording()}.buttonStyle(.borderedProminent)
                } else {
                    Button{ s.importAudio() }label:{Label("Import audio…",systemImage:"folder")}
                    Button{ s.record() }label:{Label("Record take",systemImage:"mic.fill")}.buttonStyle(.borderedProminent)
                }
            }.disabled(s.busy)
            if s.clip == nil || s.recording {
                Text(s.recording ? "Thinking pauses are fine. Capture stops at 75 minutes." : "Record once or choose a local file. Each pass uses the same audio.").foregroundStyle(.secondary)
            } else { AudioStrip(s:s) }
        }
        Card {
            HStack {
                label("Reference passage")
                Spacer()
                Picker("",selection:Binding(get:{s.script},set:s.changeScript)){
                    ForEach(Script.allCases,id:\.self){Text($0.rawValue).tag($0)}
                }.labelsHidden().frame(width:175)
            }
            Text(s.script.cue).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            TextEditor(text:$s.reference).font(.system(size:18,design:.serif)).lineSpacing(4)
                .scrollContentBackground(.hidden).frame(minHeight:188,idealHeight:190)
                .autocorrectionDisabled()
            Divider()
            HStack {
                Text("Names").fontWeight(.medium)
                TextField("Separate names with commas",text:$s.glossary).textFieldStyle(.plain).padding(.leading,5)
                Toggle("Bias recognition",isOn:$s.useHints).help("Supply names to Ultra and Whisper. Apple SpeechTranscriber gets no hints.")
                Toggle("Voice commands",isOn:$s.commands)
            }
        }.disabled(s.locked)
        Card {
            HStack {
                label("Comparison")
                Spacer()
                Button("\(s.engines.count) of 3 selected  ›"){s.page = .models}.buttonStyle(.link)
            }
            HStack(spacing:20){
                Picker("Replay",selection:$s.speed){ ForEach(Speed.allCases,id:\.self){Text($0.rawValue).tag($0)} }
                Picker("Gemma",selection:$s.load){ ForEach(Load.allCases,id:\.self){Text($0.rawValue).tag($0)} }
            }
            Text(s.speed == .realtime ? "Measures live updates during paced replay. Gemma state is a manual label." : "Runs without waiting between windows. Live latency is omitted. Gemma state is a manual label.").font(.callout).foregroundStyle(.secondary)
        }.disabled(s.locked)
        if s.busy {
            HStack{
                Text(s.work);ProgressView(value:s.fraction).frame(maxWidth:.infinity)
                Button("Cancel"){s.task?.cancel()}
            }
            if !s.preview.isEmpty {Text(s.preview).font(.system(size:16,design:.serif)).foregroundStyle(.secondary)}
        } else {
            HStack {
                Text(s.engines.isEmpty ? "Choose local engines to begin." : s.clip == nil ? "Add a take to run the comparison." : "Pass order is randomized.").foregroundStyle(.secondary)
                Spacer()
                if s.engines.isEmpty {
                    Button("Choose engines"){s.page = .models}.buttonStyle(.borderedProminent)
                } else {
                    Button("Run comparison"){s.run()}.buttonStyle(.borderedProminent).disabled(s.clip == nil)
                }
            }.controlSize(.large).disabled(s.recording)
        }
    }
}
struct EngineView:View {
    @ObservedObject var s:LabState
    var body:some View {
        Text("Use only trusted local model files. This lab never fetches weights.").foregroundStyle(.secondary)
        ForEach(Engine.allCases){e in
            Card {
                HStack{
                    Toggle("",isOn:Binding(get:{s.enabled.contains(e)},set:{if $0 {s.enabled.insert(e)} else {s.enabled.remove(e)}})).labelsHidden().disabled(!s.ready(e)).accessibilityLabel("Include "+e.rawValue)
                    Text(e.rawValue).font(.headline)
                    Spacer()
                    if e == .apple {
                        if !s.appleLocales.isEmpty {
                            Picker("Locale",selection:$s.locale){ForEach(s.appleLocales,id:\.self){Text($0).tag($0)}}.frame(width:170)
                        } else {
                            Button("Refresh"){s.scanned=false;Task{await s.scan()}}
                        }
                    } else {
                        Button(e == .ultra ? "Choose folder…":"Choose file…"){s.pickEngine(e)}
                    }
                }
                Text(e.detail).font(.callout).foregroundStyle(.secondary)
                if e == .apple {
                    Text(s.scanned ? (s.appleLocales.isEmpty ? (s.missingApple ? "Indian English is listed, but Apple reports missing speech assets." : "No ready SpeechTranscriber assets found.") : "Uses the selected on-device locale. Name hints are unavailable.") : "Checking installed speech assets…")
                } else {
                    HStack{
                        Text(s.urls[e]?.lastPathComponent ?? "No model selected").lineLimit(1).truncationMode(.middle)
                        if let url=s.urls[e] {
                            Text(ByteCountFormatter.string(fromByteCount:modelBytes(url),countStyle:.file)).foregroundStyle(.secondary)
                            Button("Unload"){s.enabled.remove(e);s.urls[e]=nil}.buttonStyle(.link)
                        }
                        Spacer()
                        if e == .turbo {
                            Picker("Language",selection:$s.language){Text("English").tag("en");Text("Hindi").tag("hi");Text("Auto").tag("auto")}.frame(width:170)
                        }
                    }
                }
            }
        }
        HStack{
            Text("Installed lab models are selected on launch.").foregroundStyle(.secondary)
            Spacer()
            Button("Back to experiment"){s.page = .setup}.buttonStyle(.borderedProminent)
        }
    }
}
func modelBytes(_ url:URL)->Int64 {
        func length(_ u:URL)->Int64 {Int64((try? u.resourceValues(forKeys:[.fileSizeKey]).fileSize) ?? 0)}
        let files = url.hasDirectoryPath ? (FileManager.default.enumerator(at:url,includingPropertiesForKeys:[.fileSizeKey])?.allObjects as? [URL] ?? []) : [url]
        return files.reduce(0){$0+length($1)}
}
