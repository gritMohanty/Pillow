import Foundation

public struct Distance: Codable, Equatable {
    public var substitutions = 0, deletions = 0, insertions = 0
    public var edits: Int { substitutions + deletions + insertions }
    public init() {}
}

// Rolling rows keep memory linear even for long readings.
public func distance<T: Equatable>(_ reference: [T], _ output: [T]) -> Distance {
    var prefix = 0, n = reference.count, m = output.count
    while prefix < min(n,m), reference[prefix] == output[prefix] { prefix += 1 }
    while min(n,m) > prefix, reference[n-1] == output[m-1] { n -= 1; m -= 1 }
    var row = (0...(m-prefix)).map { i in var d = Distance(); d.insertions = i; return d }
    for i in prefix..<n {
        if i % 32 == 0 && Task.isCancelled { return Distance() }
        var diagonal = row[0]
        row[0].deletions += 1
        for j in prefix..<m {
            let k = j-prefix+1, up = row[k]
            if reference[i] != output[j] {
                if up.edits < diagonal.edits && up.edits <= row[k-1].edits {
                    diagonal = up; diagonal.deletions += 1
                } else if row[k-1].edits < diagonal.edits {
                    diagonal = row[k-1]; diagonal.insertions += 1
                } else { diagonal.substitutions += 1 }
            }
            row[k] = diagonal
            diagonal = up
        }
    }
    return row.last!
}

public func words(_ text: String, exact: Bool = false) -> [String] {
    let s = text.replacingOccurrences(of: "’", with: "'")
    let tokens = s.matches(of: /[\p{L}\p{M}\p{N}]+(?:'[\p{L}\p{M}\p{N}]+)*/)
    return tokens.map { exact ? String($0.output) : $0.output.lowercased() }
}
public func phrases(_ list: String) -> [String] {
    var seen = Set<String>()
    return list.components(separatedBy: CharacterSet(charactersIn: ",\n")).map {
        $0.trimmingCharacters(in: .whitespacesAndNewlines)
    }.filter { !$0.isEmpty && seen.insert($0).inserted }
}

public struct Score: Codable {
    public let referenceWords: Int, outputWords: Int, errors: Distance
    public let punctuationEdits: Int, formattedEdits: Int, nameHits: Int, nameTotal: Int, extraNames: Int
    public let exactSentences: Int, sentences: Int
    public var wer: Double? { referenceWords == 0 ? nil : 100 * Double(errors.edits) / Double(referenceWords) }
    public init(_ reference: String, _ output: String, glossary: [String]) {
        let a = words(reference), b = words(output)
        referenceWords = a.count; outputWords = b.count
        errors = distance(a,b)
        func marks(_ s: String) -> [Character] { s.filter { $0.isPunctuation || $0.isNewline }.map { $0 } }
        punctuationEdits = distance(marks(reference),marks(output)).edits
        func format(_ s: String) -> [String] {
            s.matches(of: /[\p{L}\p{M}\p{N}]+|[^\s]|\n/).map {String($0.output)}
        }
        formattedEdits = distance(format(reference),format(output)).edits
        func count(_ needle:[String], _ tokens:[String]) -> Int {
            guard !needle.isEmpty, needle.count <= tokens.count else {return 0}
            return (0...(tokens.count-needle.count)).reduce(0) { n,i in
                n + (tokens[i..<(i+needle.count)].elementsEqual(needle) ? 1 : 0)
            }
        }
        let x = words(reference,exact:true), y = words(output,exact:true)
        var total = 0, hit = 0, extra = 0
        for item in glossary {
            let needle = words(item,exact:true)
            let p = count(needle,x), q = count(needle,y)
            total += p; hit += min(p,q); extra += max(0,q-p)
        }
        nameTotal = total; nameHits = hit; extraNames = extra
        func split(_ s:String) -> [String] {
            s.matches(of: /[^.!?…\n]+[.!?…]*[”"]?/).map {
                String($0.output).trimmingCharacters(in:.whitespaces)
            }.filter{ !$0.isEmpty }
        }
        let expected = split(reference)
        var available = Dictionary(grouping:split(output),by:{$0}).mapValues(\.count)
        sentences = expected.count
        exactSentences = expected.reduce(0){ n,s in
            guard available[s,default:0] > 0 else { return n }
            available[s]! -= 1; return n+1
        }
    }
}

// Explicit prefix and a literal escape protect dialogue. Never delete prose by voice.
public func formatted(_ raw:String) -> String {
    let commands = ["paragraph":"\n\n","new paragraph":"\n\n","new line":"\n",
                    "open quote":"“","close quote":"”","em dash":"—","ellipsis":"…",
                    "comma":",","full stop":".","question mark":"?","semicolon":";"]
    var text = raw
    let pattern = /(?i)\b(literal\s+)?command[ ,]+(new paragraph|paragraph|new line|open quote|close quote|em dash|ellipsis|comma|full stop|question mark|semicolon)\b[.,]?/
    for m in raw.matches(of:pattern).reversed() {
        // Reverse replacements keep UTF-16 offsets valid even after non-ASCII text.
        let range = Range(NSRange(m.range,in:raw),in:text)!
        let value = m.1 == nil ? commands[m.2.lowercased()]! : "command "+m.2
        text.replaceSubrange(range,with:value)
    }
    return text.replacing(/[ \t]*\n[ \t]*/,with:"\n")
        .replacing(/[ \t]+(?=[,.;?…”—])/,with:"")
        .replacing(/([“—])[ \t]+/) { String($0.1) }
}

public struct Window: Equatable {
    public let samples: Range<Int>
    public let lastVoice: Int?
    public let forced: Bool
}
public let rate = 16000
public let maxSamples = 75*60*rate

// The cut is decided only with audio already received. Quiet frames are retained.
public func windows(_ pcm:[Float], threshold: Float = 0.004) -> [Window] {
    var result = [Window](), start = 0, last:Int?
    for i in stride(from:0,to:pcm.count,by:320) {
        let end = min(pcm.count,i+320)
        var power:Float = 0
        for j in i..<end {power += pcm[j]*pcm[j]}
        if power > Float(end-i)*threshold*threshold { last = end }
        let quiet = last.map{end-$0 >= 9600} ?? false
        let forced = end-start >= 13*rate
        if quiet || forced || end == pcm.count {
            result.append(Window(samples:start..<end,lastVoice:last,forced:forced && !quiet && last != nil))
            start=end; last=nil
        }
    }
    return result
}

public struct Pauses: Codable {
    public let seconds: [Double]
    public let firstSpeech: Double?
    public init(_ pcm:[Float]) {
        var gaps:[Double] = [], previous:Int?, first:Int?
        for i in stride(from:0,to:pcm.count,by:320) {
            let end = min(pcm.count,i+320)
            let p = pcm[i..<end].reduce(Float(0)) { $0+$1*$1 }
            if p > 0.004*0.004*Float(end-i) {
                if let previous, i-previous >= rate*9/10 { gaps.append(Double(i-previous)/Double(rate)) }
                if first == nil {first=i}
                previous=end
            }
        }
        seconds = gaps; firstSpeech = first.map{ Double($0)/Double(rate) }
    }
}
