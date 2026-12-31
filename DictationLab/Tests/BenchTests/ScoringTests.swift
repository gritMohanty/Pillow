import Foundation
import Bench
func check<T: Equatable>(_ actual: T, _ expected: T, line:Int = #line) {
    if actual != expected {fatalError("Check failed on line \(line)")}
}
func checkNil<T>(_ actual:T?) {precondition(actual == nil)}


@main struct Check {
    static func main() { let c = Check(); c.testVoice(); c.testTokens(); c.testCommands(); c.testPause(); c.testReading(); print("Scoring, commands, UTF-8 and six pause lengths and 1,000-word guided reading passed") }
    func testReading() {
        let original=Reading.reference
        check(words(original).count,1000)
        check(original.split(whereSeparator: { $0.isWhitespace }).count,1000)
        check(Reading.sections.count,Reading.pauses.count+1)
        check(Reading.pauses,[5,10,15,30,60])
        check(Reading.matches(in:original),[true,true,true,true,true])
        let shortened=original.replacingOccurrences(of:Reading.openings[2],with:"")
        check(Reading.matches(in:shortened),[true,true,false,true,true])
        check(Reading.matches(in:""),[false,false,false,false,false])
        for term in phrases(Reading.glossary) {check(words(original,exact:true).contains(term),true)}
        let score=Score(original,original,glossary:phrases(Reading.glossary))
        check(score.referenceWords,1000)
        check(score.errors.edits,0)
        check(score.nameHits,score.nameTotal)
        print("Scored name mentions:",score.nameTotal,"· Phrase checks:",Reading.openings)
    }
    func testVoice() {
        let s = Score("No, no. I wasn’t.", "No. I wasn't.",glossary:[])
        check(s.errors.deletions,1); check(s.wer,25)
        check(s.punctuationEdits,2)
        checkNil(Score("","Noise",glossary:[]).wer)
        check(Score("","Noise",glossary:[]).errors.insertions,1)
        check(Score("Only. Only.","Only.",glossary:[]).exactSentences,1)
    }
    func testTokens(){
        let s = Score("Kavi, Kavi. Blue Hill", "kavi Kavi Blue Hills",glossary:["Kavi","Blue Hill"])
        check(s.nameTotal,3); check(s.nameHits,1)
        check(s.errors.substitutions,1)
        check(words("मैं ठीक हूँ").count,3)
        check(distance([1,2,3],[2,3,4]).edits,2)
        check(distance([1],[1,1,1]).insertions,2)
    }
    func testCommands() {
        check(formatted("New paragraph. Literal command comma"),"New paragraph. command comma")
        check(formatted("🪶 Hi command comma Sam command paragraph command open quote Hey command close quote"),"🪶 Hi, Sam\n\n“Hey”")
        check(formatted("Scratch that."),"Scratch that.")
    }
    func testPause(){
        let signal = [Float](repeating:0.05,count:rate)
        for seconds in [1,5,15,30,60,120] {
            let pcm = signal + [Float](repeating:0,count:seconds*rate) + signal
            let slices = windows(pcm)
            check(slices.flatMap { Array(pcm[$0.samples]) },pcm)
            check(Pauses(pcm).seconds,[Double(seconds)])
            check(slices.last?.lastVoice,pcm.count)
        }
    }
}
