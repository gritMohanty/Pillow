import SwiftUI
import Bench

extension LabState {
    func title(_ i:Int)->String {
        reveal ? "\(i+1)  ·  "+trials[i].report.engine.rawValue : "Pass \(i+1)"
    }
}
struct ReviewView:View {
    @ObservedObject var s:LabState
    var body:some View {
        let t=s.trials[s.selected], r=t.report
        let review=$s.trials[s.selected].report.review
        HStack{
            Picker("Transcript",selection:Binding(get:{s.selected},set:{s.selected=$0;s.selectedGroup=nil})) {
                ForEach(s.trials.indices,id:\.self){i in Text(s.title(i)).tag(i)}
            }.frame(width:290).disabled(s.locked)
            Spacer()
            Text(r.script.rawValue+"   ·   "+r.speed.rawValue+"   ·   "+clock(r.duration)).foregroundStyle(.secondary)
        }
        if s.clip?.id == r.clip {Card{AudioStrip(s:s)}}
        else {Text("The audio for this earlier take has been released.").foregroundStyle(.secondary)}
        Card {
            HStack {
                label("Correction pass")
                Spacer()
                if s.editing {
                    TimelineView(.periodic(from:.now,by:1)){_ in Text(clock(now()-s.reviewStart)).monospacedDigit()}
                    Button("Finish corrections"){s.finishReview()}.buttonStyle(.borderedProminent)
                } else if s.busy {ProgressView().controlSize(.small)}
                else if let time=r.review.seconds {
                    Text(num(time," s")+"   ·   \(r.review.changes ?? 0) edits")
                    Button("Reset review"){s.externalInputs=[:];s.trials[s.selected].edited=t.base;s.trials[s.selected].report.review=Review()}
                } else {
                    Button("Start timed edit"){s.startReview()}.buttonStyle(.borderedProminent)
                }
            }
            if s.editing {
                TextEditor(text:$s.trials[s.selected].edited).font(.system(size:18,design:.serif)).lineSpacing(5)
                    .scrollContentBackground(.hidden).frame(height:220).autocorrectionDisabled()
            } else {
                ScrollView {Text(t.edited.isEmpty ? "No words recognized." : t.edited).font(.system(size:18,design:.serif)).lineSpacing(5).frame(maxWidth:.infinity,alignment:.leading).textSelection(.enabled)}.frame(minHeight:92,maxHeight:240)
            }
            Divider()
            DisclosureGroup("Original recognition"){Text(t.raw).frame(maxWidth:.infinity,alignment:.leading).textSelection(.enabled)}
            if !t.ref.isEmpty {DisclosureGroup("Reference"){Text(t.ref).frame(maxWidth:.infinity,alignment:.leading).textSelection(.enabled)}}
        }
        Card {
            label("Listening notes")
            if let checks=r.openingMatches {
                DisclosureGroup("After pauses  ·  \(checks.filter{$0}.count) of \(checks.count) openings matched") {
                    VStack(alignment:.leading,spacing:8) {
                        ForEach(Reading.openings.indices,id:\.self) { i in
                            HStack {
                                Text("\(Reading.pauses[i]) s").monospacedDigit().frame(width:42,alignment:.trailing)
                                Text(Reading.openings[i]+"…")
                                Spacer()
                                Text(checks[i] ? "Matched" : "Check audio")
                                    .foregroundStyle(checks[i] ? pine : Color.orange)
                            }
                        }
                        Text("Checks the first five words anywhere in the raw transcript, ignoring case and punctuation. Listen before counting any loss.").font(.callout).foregroundStyle(.secondary)
                    }.padding(.top,6)
                }
            }
            Text("Count lost phrases, especially after pauses. Leave unmeasured fields blank.").foregroundStyle(.secondary)
            HStack{
                field("Lost phrases",review.dropped)
                field("Interruptions",review.interruptions)
                field("False commands",review.falseCommands)
                field("Invented phrases",review.hallucinations)
            }
            DisclosureGroup("External measurements"){
                HStack{
                    field("Gemma tok/s",review.gemmaTPS)
                    field("GPU %",review.gpu)
                    field("ANE %",review.ane)
                    field("Watts",review.watts)
                    field("Typing lag ms",review.typingMS)
                }.padding(.top,6)
            }
            DisclosureGroup("Rate this pass from 1 to 5"){
                VStack{
                    ForEach(criteria.indices,id:\.self){i in
                        HStack {
                            Text(criteria[i]+"  ·  \(weights[i])%")
                            Spacer()
                            Picker("",selection:review.ratings[i]){
                                Text("—").tag(0)
                                ForEach(1...5,id:\.self){n in Text("\(n)").tag(n)}
                            }.labelsHidden().pickerStyle(.segmented).frame(width:255)
                        }
                    }
                }.padding(.top,8)
            }
        }.disabled(s.locked)
        HStack{
            Text("A score of 5 is best. Ratings never override a lost passage.").font(.callout).foregroundStyle(.secondary)
            Spacer()
            Button("View scorecard"){s.stopPlaying();s.page = .scores}.disabled(s.locked)
        }
    }
    func field<T:LosslessStringConvertible>(_ name:String,_ value:Binding<T?>)->some View {
        let key=String(s.selected)+name
        return VStack(alignment:.leading) {
            Text(name).font(.callout)
            TextField("—",text:Binding(get:{s.externalInputs[key] ?? value.wrappedValue.map(String.init) ?? ""},set:{
                if $0.isEmpty {value.wrappedValue=nil;s.externalInputs[key]=nil}
                else if let n=Double($0),n.isFinite,n>=0,let v=T($0) {value.wrappedValue=v;s.externalInputs[key]=$0}
            })).textFieldStyle(.roundedBorder)
        }
    }
}

struct ResultsView:View {
    @ObservedObject var s:LabState
    var groups:[UUID] {s.trials.map(\.report.group).reduce(into:[]){if !$0.contains($1){$0.append($1)}}}
    var indices:[Int] {s.trials.indices.filter {s.trials[$0].report.group == (s.selectedGroup ?? s.trials[s.selected].report.group)}}
    var body:some View {
        let visible=indices, first=s.trials[visible.first ?? 0].report
        let rows=visible.map {metrics(s.trials[$0].report)}
        HStack {
            Picker("Comparison",selection:Binding(get:{first.group},set:{s.selectedGroup=$0})){
                ForEach(groups.indices,id:\.self){i in Text("Run \(i+1)").tag(groups[i])}
            }.frame(width:195)
            Spacer()
            Text(first.script.rawValue+"   ·   "+clock(first.duration)+"   ·   "+first.speed.rawValue+"   ·   Gemma "+first.load.rawValue).foregroundStyle(.secondary)
        }
        Card {
            HStack{
                label("Measure").frame(width:194,alignment:.leading)
                ForEach(visible,id:\.self){i in
                    Button(s.title(i)){s.selected=i;s.page = .review}.buttonStyle(.link)
                        .frame(maxWidth:.infinity,alignment:.trailing)
                }
            }
            if let items=rows.first {
                ForEach(items.indices,id:\.self){i in
                    if items[i].1 == "#" {
                        Divider();label(items[i].0)
                    } else {
                        HStack {
                            Text(items[i].0).foregroundStyle(.secondary).frame(width:194,alignment:.leading)
                            ForEach(rows.indices,id:\.self){j in
                                Text(rows[j][i].1).monospacedDigit().frame(maxWidth:.infinity,alignment:.trailing)
                            }
                        }
                    }
                }
            }
        }
        if !first.pauses.seconds.isEmpty {
            Text("Estimated pauses  ·  "+first.pauses.seconds.prefix(30).map{num($0," s")}.joined(separator:", ")).foregroundStyle(.secondary)
        }
        Text("CPU and memory cover the lab process, including audio and UI. Apple recognition can run in another process. Latency uses replay time. A dash means unavailable or unmeasured.").font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
    }
    func metrics(_ r:Report)->[(String,String)] {
        let t=r.stats, q=r.score, v=r.review
        let n=Double(v.correctedWords ?? 0)
        let scale:Double?=n>0 ? 1000/n : nil
        func count(_ value:Int?)->String {value.map(String.init) ?? "—"}
        func normalized(_ value:Double?)->String {guard let scale,let value else{return "—"};return num(value*scale)}
        return [
            ("Correction effort","#"),
            ("Minutes / 1,000 words",normalized(v.seconds.map{$0/60})),
            ("Edits / 1,000 words",normalized(v.changes.map{Double($0)})),
            ("Effective words / min",v.seconds.map{num(n*60/(r.duration+$0))} ?? "—"),
            ("Weighted rating",num(v.weighted," / 100")),
            ("Lost phrases",count(v.dropped)),("Interruptions",count(v.interruptions)),
            ("Invented phrases",count(v.hallucinations)),("False commands",count(v.falseCommands)),
            ("Accuracy","#"),
            ("Post-pause openings",r.openingMatches.map{"\($0.filter{$0}.count) / \($0.count)"} ?? "—"),
            ("Word error rate",num(q?.wer,"%")),
            ("Raw WER before commands",num(r.rawScore?.wer,"%")),
            ("Substitutions",count(q?.errors.substitutions)),("Missing words",count(q?.errors.deletions)),
            ("Extra words",count(q?.errors.insertions)),("Punctuation edits",count(q?.punctuationEdits)),
            ("Formatted token edits",count(q?.formattedEdits)),
            ("Exact sentences",q.map{"\($0.exactSentences) / \($0.sentences)"} ?? "—"),
            ("Exact name mentions",q.map{"\($0.nameHits) / \($0.nameTotal)"} ?? "—"),
            ("Extra name mentions",count(q?.extraNames)),
            ("Language",r.locale),("Hints supplied",String(r.hints)),
            ("Timing","#"),("First mic buffer",num(r.micSeconds," s",3)),("Load",num(t.loadSeconds," s",2)),
            ("First text from start",num(t.firstText," s",2)),("First text from voice",num(t.firstAfterVoice," s",2)),
            ("Median update",num(t.medianUpdate," s",2)),("Changed previews",String(t.revisions)),
            ("Median final lag",num(t.medianFinalLag," s",2)),("Longest final lag",num(t.maxFinalLag," s",2)),
            ("End backlog",num(t.finishDelay," s",2)),("Replay time",num(t.replaySeconds," s",2)),
            ("Fast replay speed",r.speed == .batch ? num(r.duration/t.replaySeconds,"×") : "—"),
            ("Forced window cuts",r.engine == .apple ? "—":String(t.forcedCuts)),
            ("Resources","#"),
            ("CPU average / peak",num(t.avgCPU,"%",0)+" / "+num(t.peakCPU,"%",0)),
            ("Model on disk",r.modelBytes.map{ByteCountFormatter.string(fromByteCount:$0,countStyle:.file)} ?? "System"),("Before load",num(t.baseMB," MiB",0)),("Loaded",num(t.readyMB," MiB",0)),
            ("Peak footprint",num(t.peakMB," MiB",0)),("Growth since load",num(t.endMB-t.readyMB," MiB",0)),
            ("System swap change",num(t.swapChangeMB," MiB",0)),
            ("Highest thermal state",["Nominal","Fair","Serious","Critical"][min(3,t.thermalPeak)]),
            ("External readings","#"),("Gemma tokens / second",num(v.gemmaTPS)),
            ("GPU / Neural Engine",num(v.gpu,"%")+" / "+num(v.ane,"%")),
            ("Power",num(v.watts," W")),("Typing lag",num(v.typingMS," ms"))
        ]
    }
}
