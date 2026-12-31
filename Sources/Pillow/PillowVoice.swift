import Foundation

// Shared disk format. Only the lab writes this file. Each recording takes a snapshot.
struct PillowVoice: Codable, Equatable {
    static let labID = "local.pillowresearch.DictationLab"
    static let showSettings = Notification.Name(labID + ".showVoiceSettings")
    static let filename = "PillowVoice.json"
    var version = 1
    var vocabulary = ""
    var bias = true
    var weight = 4.5
    var commands = true
    var silence = 0.8
    var thresholdDB = -48.0
    var preview = 0.6

    static func read(_ url: URL) throws -> PillowVoice {
        do {
            let prefs = try JSONDecoder().decode(Self.self, from: Data(contentsOf:url))
            try prefs.validate()
            return prefs
        } catch CocoaError.fileReadNoSuchFile { return Self() }
    }

    func validate() throws {
        guard version == 1, (1...6).contains(weight), (0.4...2.5).contains(silence),
              (-65 ... -30).contains(thresholdDB), (0.4...2).contains(preview) else {
            throw Problem("Unsupported dictation settings. Check the values in Dictation Lab.")
        }
        guard vocabulary.utf8.count <= 65536 else { throw Problem("Keep vocabulary under 64 KB.") }
        var counts = [String:Int]()
        for (section, name) in try entries() {
            guard name.count <= 100 else { throw Problem("Keep each entry under 101 characters.") }
            counts[section,default:0] += 1
        }
        let shared = counts.removeValue(forKey:"") ?? 0
        guard shared + (counts.values.max() ?? 0) <= 200 else {
            throw Problem("Use up to 200 entries per manuscript, including shared words.")
        }
    }

    private func entries() throws -> [(String,String)] {
        var section = "", result = [(String,String)]()
        for line in vocabulary.components(separatedBy:.newlines) {
            let word = line.trimmingCharacters(in:.whitespaces)
            if word.hasPrefix("[") {
                guard word.hasSuffix("]") else { throw Problem("Close manuscript titles with a right bracket.") }
                section = String(word.dropFirst().dropLast()).trimmingCharacters(in:.whitespaces).lowercased()
            } else if !word.isEmpty {
                result.append((section,word))
            }
        }
        return result
    }

    func hints(for title:String) throws -> [String] {
        guard bias else { return [] }
        let key = title.trimmingCharacters(in:.whitespacesAndNewlines).lowercased()
        var seen = Set<String>()
        return try entries().compactMap { section, word in
            guard section.isEmpty || section == key, seen.insert(word).inserted else { return nil }
            return word
        }
    }
}
