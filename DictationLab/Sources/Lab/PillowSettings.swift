import SwiftUI

@MainActor final class PillowSettings: ObservableObject {
    @Published var draft = PillowVoice()
    @Published var saved = PillowVoice()
    @Published var message = ""
    @Published var failed = false
    let file = URL.applicationSupportDirectory.appendingPathComponent(PillowVoice.filename)
    init() {
        do {
            saved = try PillowVoice.read(file)
            draft = saved
        } catch {
            failed = true
            message = "Couldn’t read settings. Saving will replace the unreadable file."
        }
    }
    func save() {
        do {
            try draft.validate()
            let fm = FileManager.default
            try fm.createDirectory(at:file.deletingLastPathComponent(),withIntermediateDirectories:true)
            let data = try JSONEncoder().encode(draft)
            try data.write(to:file,options:.atomic)
            try fm.setAttributes([.posixPermissions:0o600],ofItemAtPath:file.path)
            saved = draft
            failed = false
            message = "Saved locally. Pillow will use these settings on your next dictation."
        } catch {
            failed = true
            message = error.localizedDescription
        }
    }
}

struct PillowSettingsView: View {
    @ObservedObject var model:PillowSettings
    func control(_ title:String, _ binding:Binding<Double>, _ range:ClosedRange<Double>, _ step:Double, _ unit:String = "") -> some View {
        HStack {
            Text(title).frame(width:144,alignment:.leading)
            Slider(value:binding,in:range,step:step).accessibilityLabel(title)
            Text(num(binding.wrappedValue,unit,step == 1 ? 0 : 1)).monospacedDigit().frame(width:74,alignment:.trailing)
        }
    }
    var body:some View {
        VStack(alignment:.leading,spacing:16) {
            Card {
                HStack {
                    Label("Parakeet Ultra",systemImage:"waveform").font(.headline)
                    Spacer()
                    Button("Revert"){model.draft=model.saved;model.message=""}.disabled(model.saved == model.draft)
                    Button("Save for Pillow"){model.save()}.buttonStyle(.borderedProminent).keyboardShortcut("s")
                }
                if !model.message.isEmpty && (model.failed || model.draft == model.saved) {
                    Text(model.message).foregroundStyle(model.failed ? Color.red : pine)
                } else {
                    Text(model.draft == model.saved ? "Pillow reads these settings when you start dictating. Lab experiments are separate." : "Unsaved changes. Save to apply them to your next dictation.").foregroundStyle(.secondary)
                }
            }
            Card {
                HStack {
                    label("Vocabulary")
                    Spacer()
                    Toggle("Bias recognition",isOn:$model.draft.bias).toggleStyle(.switch)
                }
                Text("Enter one name or phrase per line. Put shared words first. Start a book’s list with its title in brackets, for example [The Blue Gate]. Use [] to return to shared words.").fixedSize(horizontal:false,vertical:true)
                TextEditor(text:$model.draft.vocabulary).font(.body).frame(minHeight:132)
                    .padding(6).overlay(RoundedRectangle(cornerRadius:7).stroke(.secondary.opacity(0.3)))
                    .autocorrectionDisabled().accessibilityLabel("Pillow vocabulary")
                control("Bias strength",$model.draft.weight,1...6,0.5).disabled(!model.draft.bias)
                Text("Higher values favor listed spellings and can introduce false matches. Use at least three letters per English term and up to 200 entries per book, including shared words.").font(.callout).foregroundStyle(.secondary)
            }
            Card {
                label("Listening")
                control("Pause before insert",$model.draft.silence,0.4...2.5,0.1," s")
                control("Voice threshold",$model.draft.thresholdDB,-65 ... -30,1," dB")
                control("Preview interval",$model.draft.preview,0.4...2,0.1," s")
                Text("Lower the threshold for a softer voice. Longer preview intervals reduce processing. Silence never ends a session.").foregroundStyle(.secondary)
                Divider()
                Toggle("Spoken formatting",isOn:$model.draft.commands)
                Text("Say “command” followed by new paragraph, new line, open quote, close quote, comma, full stop, question mark, exclamation mark, em dash, colon, semicolon or ellipsis. Say “literal command” to write the word command.").foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
                Button("Restore default controls"){let words=model.draft.vocabulary;model.draft=PillowVoice();model.draft.vocabulary=words}
            }
            Label("Settings and vocabulary stay on this Mac, even when you clear a comparison.",systemImage:"lock").foregroundStyle(.secondary)
        }
    }
}
