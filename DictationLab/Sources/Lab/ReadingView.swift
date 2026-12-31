import SwiftUI
import Bench

struct ReadingView:View {
    @ObservedObject var s:LabState

    var body:some View {
        VStack(alignment:.leading,spacing:14) {
            HStack {
                if s.recording {
                    Circle().fill(.red).frame(width:9,height:9)
                    Text("Recording   "+clock(s.captured)).monospacedDigit().fontWeight(.semibold)
                    Spacer()
                    if let cue=s.pauseCue {
                        let left=remaining(cue)
                        Text(left>0 ? "Stay silent  ·  \(left) s" : "Continue reading").monospacedDigit().foregroundStyle(.secondary)
                    }
                    Button("Stop recording"){s.stopRecording()}.buttonStyle(.borderedProminent)
                } else {
                    Picker("Passage",selection:Binding(get:{s.script},set:s.changeScript)){
                        ForEach(Script.allCases,id:\.self){Text($0.rawValue).tag($0)}
                    }.labelsHidden().frame(width:187)
                    Spacer()
                    if s.clip != nil {
                        Button(s.editingReference ? "Done" : "Edit reference") {s.editingReference.toggle()}
                    }
                    Button("Import audio…"){s.importAudio()}
                    Button{ s.record() }label:{Label(s.clip == nil ? "Record take" : "New take",systemImage:"mic.fill")}
                        .buttonStyle(.borderedProminent).disabled(s.editingReference)
                }
            }.controlSize(.large).disabled(s.busy)
            if s.clip != nil && !s.recording {AudioStrip(s:s)}
            Card {
                HStack(alignment:.firstTextBaseline) {
                    Text(Reading.title).font(.system(size:23,weight:.medium,design:.serif))
                    Spacer()
                    if s.reference == Reading.reference {
                        Text("1,000 words   ·   5 pauses   ·   9–11 min").font(.callout).foregroundStyle(.secondary)
                    } else {
                        Text("\(words(s.reference).count) words   ·   Edited reference").foregroundStyle(.secondary)
                    }
                }
                if s.editingReference {
                    Text("Match what you actually said. Editing the original disables the five opening checks.").foregroundStyle(.secondary)
                    TextEditor(text:$s.reference).font(.system(size:18,design:.serif))
                        .lineSpacing(5).autocorrectionDisabled().scrollContentBackground(.hidden)
                } else {
                    if s.reference == Reading.reference {
                        Text(s.recording ? "Scroll as you read. At each pause, click Start timer and stay silent until Continue reading." :
                            "Read only the story. Keep the repetitions. Click Start timer at each pause while recording.")
                            .foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
                    }
                    Divider()
                    ScrollView {
                        VStack(alignment:.leading,spacing:16) {
                            if s.reference == Reading.reference {
                                ForEach(Reading.sections.indices,id:\.self){ i in
                                    if i>0 {pause(i-1)}
                                    prose(Reading.sections[i])
                                }
                            } else {prose(s.reference)}
                            Divider()
                            Text(s.recording ? "End of story   ·   Click Stop recording above." : "End of story")
                                .font(.callout.weight(.medium)).foregroundStyle(.secondary)
                        }.frame(maxWidth:720,alignment:.leading).padding(.horizontal,10).padding(.bottom,10)
                          .frame(maxWidth:.infinity)
                    }.id(s.takeNumber).frame(maxHeight:.infinity)
                }
                if !s.recording && !s.busy && !s.editingReference {
                    Divider()
                    Text("Pronunciation guide    ·    Rialto  (ree-AL-toh)    ·    Farooq  (fah-ROOK)    ·    Beena  (BEE-nah)")
                        .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
                }
            }
            if s.recording {
                Text("The mic stays on through every pause. Live recognition begins during replay.").foregroundStyle(.secondary)
            } else if s.busy {
                HStack {
                    Text(s.work)
                    ProgressView(value:s.fraction)
                    Button("Cancel"){s.task?.cancel()}
                }
                if !s.preview.isEmpty {Text(s.preview).font(.callout).foregroundStyle(.secondary).lineLimit(2)}
            } else {
                options
            }
        }
    }

    private var options:some View {
        VStack(alignment:.leading,spacing:10){
            HStack {
                Picker("Replay",selection:$s.speed){ForEach(Speed.allCases,id:\.self){Text($0.rawValue).tag($0)}}.frame(width:180)
                Picker("Gemma",selection:$s.load){ForEach(Load.allCases,id:\.self){Text($0.rawValue).tag($0)}}.frame(width:177)
                Spacer()
                Toggle("Bias recognition",isOn:$s.useHints).help("Off for the first run. On sends the story’s name list to Ultra and Whisper.")
                Toggle("Voice commands",isOn:$s.commands)
            }
            HStack {
                Button("\(s.engines.count) of 3 selected  ›"){s.page = .models}.buttonStyle(.link)
                Spacer()
                if let clip=s.clip {
                    let estimate=clip.duration*Double(s.engines.count)/60
                    Text(s.speed == .realtime ? "About \(Int(ceil(estimate))) min for replay" : "Fast replay skips live timing")
                        .foregroundStyle(.secondary)
                    Button("Run comparison"){s.run()}.controlSize(.large).buttonStyle(.borderedProminent)
                        .disabled(s.engines.isEmpty || s.editingReference)
                } else {
                    Text("One take for all engines. Leave both switches off for the first run.").font(.callout).foregroundStyle(.secondary)
                }
            }
        }
    }
    private func prose(_ text:String)->some View {
        Text(text).font(.system(size:20,design:.serif)).lineSpacing(5)
            .fixedSize(horizontal:false,vertical:true).frame(maxWidth:.infinity,alignment:.leading)
    }
    private func remaining(_ index:Int)->Int {
        max(0,Int(ceil(Double(Reading.pauses[index])-(s.captured-s.pauseBegan))))
    }
    private func pause(_ index:Int)->some View {
        let active=s.recording && s.pauseCue == index
        let left=remaining(index)
        return HStack {
            Image(systemName:"pause.circle")
            Text("Pause \(index+1) of 5   ·   \(Reading.pauses[index]) seconds").fontWeight(.medium)
            Spacer()
            if active {
                Text(left>0 ? "Stay silent   \(left) s" : "Continue reading").monospacedDigit().fontWeight(.semibold)
            } else if s.recording {
                Button("Start timer"){s.pauseBegan=s.captured;s.pauseCue=index}
                    .disabled(s.pauseCue.map{remaining($0)>0} ?? false)
            } else { Text("Silent cue") }
        }.padding(.horizontal,12).frame(height:44)
          .background(pine.opacity(0.12),in:RoundedRectangle(cornerRadius:9))
    }
}
