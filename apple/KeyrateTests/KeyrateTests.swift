import XCTest

// Same cases as score.test.mjs and kmp/'s ScoreTest and SessionTest. A case that fails here but passes there is a bug here.
final class ScoreTests: XCTestCase {
    func testPerfect60sRun() {
        let w = "the quick brown fox jumps".split(separator: " ").map(String.init)
        let s = stats(typed: w, target: w, seconds: 60)
        XCTAssertEqual(s.raw, 5)
        XCTAssertEqual(s.wpm, 5)
        XCTAssertEqual(s.accuracy, 100)
        XCTAssertEqual(s.correctWords, 5)
    }

    func testErrorsLowerWpmButNotRaw() {
        let s = stats(typed: ["teh", "cat"], target: ["the", "cat"], seconds: 30)
        XCTAssertEqual(s.raw, 3)
        XCTAssertEqual(s.correct, 4)
        XCTAssertEqual(s.wrong, 3)
        XCTAssertEqual(s.correctWords, 1)
        XCTAssertLessThan(s.wpm, s.raw)
    }

    func testZeroTimeDoesNotDivideByZero() {
        _ = stats(typed: [], target: [], seconds: 0)
    }
}

final class SessionTests: XCTestCase {
    private func typeAll(_ s: Session, _ ws: [String], t0: Int64 = 1_000) {
        var text = s.text
        for (i, w) in ws.enumerated() { text += "\(w) "; s.setText(text, nowMs: t0 + Int64(i) * 100) }
    }

    func testKeystrokeAccuracyCountsAFixedTypo() {
        let s = Session(mode: Mode(kind: .words, n: 2), dice: .seeded(3))
        let a = s.target[0], b = s.target[1]
        s.setText(a.hasPrefix("x") ? "y" : "x", nowMs: 1_000)
        s.setText("", nowMs: 1_100)
        s.setText("\(a) \(b) ", nowMs: 1_200)
        XCTAssertTrue(s.done)
        XCTAssertEqual(s.result?.accuracy, 100)
        let keys = 1 + a.count + 1 + b.count + 1
        XCTAssertEqual(s.keys, keys)
        XCTAssertEqual(s.hits, keys - 1)
        XCTAssertEqual(Session(mode: Mode(kind: .time, n: 15)).keyAccuracy, 100)
    }

    func testAPasteMarksTheRun() {
        let typedRun = Session(mode: Mode(kind: .words, n: 25), dice: .seeded(5))
        typeAll(typedRun, typedRun.target)
        XCTAssertTrue(typedRun.done)
        XCTAssertFalse(typedRun.pasted)
        let pastedRun = Session(mode: Mode(kind: .words, n: 25), dice: .seeded(5))
        pastedRun.setText(pastedRun.target.joined(separator: " ") + " ", nowMs: 1_000)
        XCTAssertTrue(pastedRun.done)
        XCTAssertTrue(pastedRun.pasted)
    }

    func testWordsModeFinishesAfterTheLastSpace() {
        let s = Session(mode: Mode(kind: .words, n: 25), dice: .seeded(1))
        let ws = s.target
        typeAll(s, Array(ws.dropLast()))
        XCTAssertFalse(s.done)
        s.setText(s.text + String(ws.last!.dropLast()), nowMs: 9_000)
        XCTAssertFalse(s.done)
        s.setText(s.text + String(ws.last!.last!), nowMs: 9_100)
        XCTAssertTrue(s.done) // ends on the last character, no space needed
        XCTAssertEqual(s.result?.correctWords, 25)
        XCTAssertEqual(s.result?.accuracy, 100)
    }

    func testBackspaceStepsBackOnlyIntoAWrongWord() {
        let s = Session(mode: Mode(kind: .words, n: 25), dice: .seeded(2))
        let first = s.target[0]
        XCTAssertTrue(s.setText("zz ", nowMs: 1_000))
        XCTAssertTrue(s.setText("zz", nowMs: 1_050))
        XCTAssertEqual(s.current, "zz")
        XCTAssertTrue(s.setText("\(first) ", nowMs: 1_100))
        XCTAssertFalse(s.setText(first, nowMs: 1_150)) // a correct word stays closed
        XCTAssertEqual(s.text, "\(first) ")
    }

    func testFinishedWordsCannotBeEdited() {
        let s = Session(mode: Mode(kind: .words, n: 25), dice: .seeded(8))
        s.setText("zz ", nowMs: 1_000)
        XCTAssertFalse(s.setText("yy ", nowMs: 1_100))
        XCTAssertEqual(s.text, "zz ")
    }

    func testBatchedInputLandsLikeSlowTyping() {
        let s = Session(mode: Mode(kind: .words, n: 25), dice: .seeded(9))
        let (a, b) = (s.target[0], s.target[1])
        XCTAssertTrue(s.setText("\(a) \(b) ", nowMs: 1_000))
        XCTAssertEqual(s.typed, [a, b, ""])
    }

    func testCurlyApostrophesFromThePhoneKeyboardCount() {
        for typed in ["don’t", "don‘t"] {
            let s = Session(mode: Mode(kind: .words, n: 1), pool: ["don't"])
            XCTAssertTrue(s.setText(typed, nowMs: 1_000))
            XCTAssertEqual(s.text, "don't")
            XCTAssertTrue(s.done)
            XCTAssertEqual(s.keyAccuracy, 100)
        }
    }

    func testTimedRunStopsAtNSecondsAndScoresOnN() {
        let s = Session(mode: Mode(kind: .time, n: 15), dice: .seeded(3))
        typeAll(s, Array(s.target.prefix(10)))
        s.tick(nowMs: 1_000 + 14_900)
        XCTAssertFalse(s.done)
        s.tick(nowMs: 1_000 + 15_080) // a late tick
        XCTAssertTrue(s.done)
        XCTAssertEqual(s.result?.wpm, stats(typed: Array(s.typed.dropLast()), target: s.target, seconds: 15).wpm)
    }

    func testTimedStreamRefillsBeforeTheEnd() {
        let s = Session(mode: Mode(kind: .time, n: 60), dice: .seeded(4))
        let before = s.target.count
        typeAll(s, Array(s.target.prefix(100)))
        XCTAssertGreaterThan(s.target.count, before)
    }

    func testQuoteModeEndsWithItsLastWord() {
        let s = Session(mode: Mode(kind: .quote), dice: .seeded(5))
        XCTAssertEqual(s.total, s.target.count)
        typeAll(s, s.target)
        XCTAssertTrue(s.done)
    }

    func testQuoteModeNeverRepeatsTheQuoteJustTyped() {
        for seed in UInt64(1)...40 {
            let first = Session(mode: Mode(kind: .quote), dice: .seeded(seed)).target.joined(separator: " ")
            XCTAssertNotEqual(Session(mode: Mode(kind: .quote), dice: .seeded(seed), avoid: first).target.joined(separator: " "), first)
        }
    }

    func testPunctuationAddsMarksAndNumbers() {
        let s = Session(mode: Mode(kind: .words, n: 50), punct: true, dice: .seeded(7))
        XCTAssertTrue(s.target.contains { $0.contains { !$0.isLetter } })
        XCTAssertEqual(s.target.count, 50)
    }

    func testBestAndRunsAreKept() {
        final class Mem: Store {
            var d: [String: String] = [:]
            func get(_ k: String) -> String? { d[k] }
            func put(_ k: String, _ v: String) { d[k] = v }
        }
        let store = Mem()
        let m = Mode(kind: .time, n: 60)
        XCTAssertEqual(recordRun(store, m, 50), 50)
        XCTAssertEqual(recordRun(store, m, 40), 50)
        XCTAssertEqual(recordRun(store, m, 70), 70)
        XCTAssertEqual(runs(store), [50, 40, 70])
        for _ in 0..<40 { recordRun(store, m, 1) }
        XCTAssertEqual(runs(store).count, 30)
    }

    func testEveryLanguageAndListHasItsWordsAndItsOwnBest() {
        let mode = Mode(kind: .words, n: 25)
        var keys = Set<String>()
        for lang in Lang.allCases {
            for size in WordList(lang: lang).sizes {
                let list = WordList(lang: lang, size: size)
                XCTAssertEqual(Set(list.pool).count, size, list.name)
                XCTAssertEqual(WordList(saved: list.saved), list)
                XCTAssertTrue(keys.insert(list.key(mode)).inserted)
                let s = Session(mode: mode, list: list, dice: .seeded(6))
                XCTAssertTrue(s.target.allSatisfy(Set(list.pool).contains))
                typeAll(s, s.target)
                XCTAssertEqual(s.result?.accuracy, 100, list.name)
            }
            let said = Session(mode: Mode(kind: .quote), list: WordList(lang: lang)).target.joined(separator: " ")
            XCTAssertTrue(WordList(lang: lang).sayings.contains(said))
        }
        XCTAssertEqual(WordList().key(mode), mode.key) // bests saved before the lists stay
        XCTAssertEqual(WordList(saved: ""), WordList())
        XCTAssertEqual(WordList(saved: "es:5000"), WordList(lang: .es)) // only English has 5,000
    }

    func testADeadKeyWaitsForItsLetter() {
        XCTAssertTrue(deadKey("caf´", after: "caf"))
        XCTAssertFalse(deadKey("café", after: "caf"))
        XCTAssertFalse(deadKey("caf", after: "caf"))
    }

    func testMissesBlameTheKeyThatShouldHaveBeenPressed() {
        let s = Session(mode: Mode(kind: .words, n: 2), dice: .seeded(3))
        let a = s.target[0], first = String(a.first!).lowercased()
        s.setText(first == "x" ? "y" : "x", nowMs: 1_000)
        s.setText("", nowMs: 1_050)
        XCTAssertEqual(s.misses, [first: 1]) // fixed, still a miss
        s.setText(a, nowMs: 1_100)
        s.setText(a + "z", nowMs: 1_150) // an extra letter should have been the space
        XCTAssertEqual(s.misses[" "], 1)
    }

    func testCurveTakesOneReadingPerWholeSecondAndStopsWithATimedRun() {
        let s = Session(mode: Mode(kind: .time, n: 3), dice: .seeded(4))
        s.setText(String(s.target[0].first!), nowMs: 1_000)
        XCTAssertEqual(s.curve, [])
        s.tick(nowMs: 3_200)
        XCTAssertEqual(s.curve, [1.0, 2.0].map { stats(typed: s.typed, target: s.target, seconds: $0).wpm })
        s.tick(nowMs: 9_000)
        XCTAssertTrue(s.done)
        XCTAssertEqual(s.curve.count, 3)
    }

    @MainActor func testPeopleFromBeforePlansKeepEverything() {
        for old in ["2.0.0", "2.2.0", "2.5.1", "4", "7", "8"] { XCTAssertTrue(ProPlan.app.hadItBefore(old), old) }
        for new in ["2.6.0", "2.10.0", "9", "12"] { XCTAssertFalse(ProPlan.app.hadItBefore(new), new) }
    }
}
