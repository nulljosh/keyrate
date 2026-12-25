import Foundation

enum Kind { case time, words, quote, drill }

struct Mode: Equatable {
    let kind: Kind
    var n = 0
    var label: String {
        switch kind {
        case .time: "\(n)"
        case .words: "\(n) words"
        case .quote: "quote"
        case .drill: "drill"
        }
    }
    var key: String { "best:\(kind):\(n)" }
}

let modes = [
    Mode(kind: .time, n: 15), Mode(kind: .time, n: 30), Mode(kind: .time, n: 60),
    Mode(kind: .words, n: 25), Mode(kind: .words, n: 50), Mode(kind: .quote), Mode(kind: .drill, n: 25),
]

/// The languages you can type in, as on the web (web/lang.js).
enum Lang: String, CaseIterable {
    case en, es, fr, de, pt
    var name: String {
        switch self {
        case .en: "English"
        case .es: "Español"
        case .fr: "Français"
        case .de: "Deutsch"
        case .pt: "Português"
        }
    }
}

/// The words a test draws from: a language, and how many of its most common words.
struct WordList: Equatable {
    var lang = Lang.en
    var size = 1000

    /// The sizes this language has. Only English has 5,000 words.
    var sizes: [Int] { lang == .en ? [1000, 5000, 200] : [1000, 200] }
    var sizeLabel: String { size >= 1000 ? "\(size / 1000)k" : "\(size)" }
    var name: String { "\(lang.name) \(sizeLabel)" }

    /// Every word loaded for the language; drill draws from all of them.
    var all: [String] {
        switch lang {
        case .en: size == 5000 ? words + moreWords : words
        case .es: esWords
        case .fr: frWords
        case .de: deWords
        case .pt: ptWords
        }
    }
    var pool: [String] { Array(all.prefix(size)) }
    var sayings: [String] {
        switch lang {
        case .en: quotes
        case .es: esQuotes
        case .fr: frQuotes
        case .de: deQuotes
        case .pt: ptQuotes
        }
    }

    /// Every list and language keeps its own best. The English 1k list keeps the keys it always had.
    func key(_ mode: Mode) -> String {
        let sized = mode.kind == .time || mode.kind == .words
        return mode.key + (sized && size != 1000 ? ":\(size)" : "") + (lang == .en ? "" : ":\(lang.rawValue)")
    }
}

extension WordList {
    /// The choice as the store keeps it under "list", like "es:200". Anything it cannot read is the English 1k list.
    var saved: String { "\(lang.rawValue):\(size)" }
    init(saved: String) {
        let p = saved.split(separator: ":").map(String.init)
        self.init(lang: Lang(rawValue: p.first ?? "") ?? .en)
        if p.count == 2, let n = Int(p[1]), sizes.contains(n) { size = n }
    }
}

/// True when `new` only adds a dead key still waiting for its letter: ´ then e makes é, and the ´ is not a miss.
func deadKey(_ new: String, after old: String) -> Bool {
    new.count == old.count + 1 && new.hasPrefix(old) && "´`^¨~".contains(new.last!)
}

/// Drill: words heavy in the letters you miss, ranked by the share of each word that is weak (score.js drillPool).
/// No weak letters yet, or too few matching words: the plain list.
func drillPool(_ all: [String], weak: [String], min: Int = 60) -> [String] {
    let set = Set(weak.filter { $0.count == 1 && $0.first!.isLetter })
    guard !set.isEmpty else { return all }
    let ranked = all.map { w in (w, Double(w.filter { set.contains(String($0)) }.count) / Double(w.count)) }
        .filter { $0.1 > 0 }.sorted { $0.1 > $1.1 }
    return ranked.count >= min ? ranked.prefix(Swift.max(min, (ranked.count + 1) / 2)).map(\.0) : all
}

/// Dice the tests can seed. `int(k)` is 0..<k, `double()` is 0..<1.
struct Dice {
    var int: (Int) -> Int
    var double: () -> Double
    static let system = Dice(int: { Int.random(in: 0..<$0) }, double: { Double.random(in: 0..<1) })
    static func seeded(_ seed: UInt64) -> Dice {
        final class State { var s: UInt64; init(_ s: UInt64) { self.s = s } }
        let st = State(seed)
        func next() -> UInt64 { // splitmix64
            st.s &+= 0x9E3779B97F4A7C15
            var z = st.s
            z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
            z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
            return z ^ (z >> 31)
        }
        return Dice(int: { Int(next() % UInt64($0)) }, double: { Double(next() >> 11) / Double(1 << 53) })
    }
}

/// The paste rule: one input that adds more than this many characters is a paste, not typing (session.js PASTE_MAX).
let pasteMax = 20

/// One test, same rules as app/index.html and kmp/Session.kt. The view feeds it text and clock readings.
/// Not @Observable (macOS 14 / iOS 17 only): the view bumps its `clock` state after every change instead, which works back to macOS 13 / iOS 16.
final class Session {
    let mode: Mode
    let list: WordList
    private let punct: Bool
    private let dice: Dice
    private let pool: [String]
    private(set) var target: [String] = []
    private(set) var typed: [String] = [""]
    private(set) var done = false
    private(set) var result: Stats?
    private var startMs: Int64 = 0
    /// Every character that arrived, judged when it arrived (keystroke accuracy).
    private(set) var keys = 0
    private(set) var hits = 0
    private var perSec: [Int: Int] = [:] // keys that arrived in each second of the run
    /// How even the keys per second were, 0 to 100 (score.js consistency).
    private(set) var consistency = 100
    /// Key to the times it should have been pressed and was not (score.js missedKey).
    private(set) var misses: [String: Int] = [:]
    /// Wpm at the end of each whole second.
    private(set) var curve: [Int] = []
    /// A burst of more than pasteMax characters in one input: the run cannot set a best.
    private(set) var pasted = false
    /// What the finished run is scored on, shown in the counter once it is over.
    private(set) var scoredSeconds = 0.0
    var elapsed: String { mode.kind == .time ? "\(Int(scoredSeconds.rounded()))s" : String(format: "%.1fs", scoredSeconds) }

    /// `pool` replaces the word list (drill passes the words built from your weak keys).
    init(mode: Mode, list: WordList = WordList(), punct: Bool = false, dice: Dice = .system, avoid: String? = nil, pool: [String]? = nil) {
        self.mode = mode
        self.list = list
        self.pool = pool ?? (mode.kind == .drill ? list.all : list.pool)
        self.punct = punct
        self.dice = dice
        switch mode.kind {
        case .quote: // never the quote just typed
            let pool = list.sayings.filter { $0 != avoid }
            target = pool[dice.int(pool.count)].split(separator: " ").map(String.init)
        case .words, .drill: target = pick(mode.n)
        case .time: target = pick(120)
        }
    }

    /// Words to finish in word and quote mode, seconds in timed mode.
    var total: Int { mode.kind == .quote ? target.count : mode.n }
    var started: Bool { startMs != 0 }
    var current: String { typed.last ?? "" }
    /// Every word typed so far, joined by spaces. This is what the hidden input holds.
    var text: String { typed.joined(separator: " ") }

    func remaining(nowMs: Int64) -> Int {
        guard started else { return mode.n }
        return max(0, Int((Double(mode.n) - Double(nowMs - startMs) / 1000).rounded(.up)))
    }

    /// The hidden input now holds `text`. Taking the whole text, not one keystroke, means batched or
    /// pasted input lands the same as slow typing. False means the edit was refused (a finished word
    /// was changed, or a space was deleted to reopen a correct word); put `self.text` back in the input.
    @discardableResult
    func setText(_ text: String, nowMs: Int64) -> Bool {
        if done { return false }
        // The iPhone keyboard's smart punctuation curls apostrophes; the words use straight ones.
        let text = text.replacingOccurrences(of: "’", with: "'").replacingOccurrences(of: "‘", with: "'")
        let p = text.split(separator: " ", omittingEmptySubsequences: false).map(String.init)
        let c = min(p.count, typed.count) - 1 // words that must be untouched
        guard p.count <= target.count || (p.count == target.count + 1 && p.last!.isEmpty),
              Array(p.prefix(c)) == Array(typed.prefix(c)) else { return false }
        if p.count >= typed.count {
            guard p[c..<(p.count - 1)].allSatisfy({ !$0.isEmpty }) else { return false } // new commits are real words
        } else if p.count == typed.count - 1 {
            guard typed.last!.isEmpty, typed[c] != target[c], p.last! == typed[c] else { return false } // step back, wrong words only
        } else {
            return false
        }
        if !started && !text.isEmpty { startMs = nowMs }
        sample(nowMs: nowMs)
        let before = self.text
        let limit = mode.kind == .time ? p.count : total + 1
        typed = p.prefix(limit).enumerated().map { i, w in String(w.prefix((i < target.count ? target[i].count : 0) + 8)) }
        let k0 = keys
        tally(before)
        if started { perSec[Int((nowMs - startMs) / 1000), default: 0] += keys - k0 }
        // Word and quote mode end on the last character of a correct last word; a wrong one still needs the space.
        let lastRight = typed.count == total && total > 0 && typed[total - 1] == target[total - 1]
        if mode.kind != .time && (typed.count > total || lastRight) {
            finish(nowMs: nowMs)
        } else if mode.kind == .time && typed.count > target.count - 30 {
            target += pick(60)
        }
        return true
    }

    /// Keystroke accuracy: each character added since the last text counts once, right or wrong when it landed,
    /// so a typo you later fix still counts here (the final-text accuracy in stats() forgives it). session.js is the twin.
    private func tally(_ before: String) {
        let b = Array(before), a = Array(text)
        var i = 0
        while i < b.count && i < a.count && b[i] == a[i] { i += 1 }
        if a.count - i > pasteMax { pasted = true }
        var start = 0
        for (wi, w) in typed.enumerated() {
            let wc = Array(w), t = wi < target.count ? Array(target[wi]) : []
            var c = max(0, i - start)
            while c <= wc.count && start + c < a.count {
                keys += 1
                if c < wc.count ? (c < t.count && wc[c] == t[c]) : (w == (wi < target.count ? target[wi] : "")) { hits += 1 }
                if let m = missedKey(wc, t, c) { misses[m, default: 0] += 1 }
                c += 1
            }
            start += wc.count + 1
        }
    }

    var keyAccuracy: Int { keys > 0 ? Int((Double(hits) / Double(keys) * 100).rounded()) : 100 }

    /// One wpm reading per whole second, taken before the keystroke that arrives after it.
    private func sample(nowMs: Int64) {
        guard started else { return }
        let s = Int((nowMs - startMs) / 1000), end = mode.kind == .time ? min(s, mode.n) : s
        while curve.count < end { curve.append(stats(typed: typed, target: target, seconds: Double(curve.count + 1)).wpm) }
    }

    func tick(nowMs: Int64) {
        sample(nowMs: nowMs)
        if !done && started && mode.kind == .time && nowMs - startMs >= Int64(mode.n) * 1000 { finish(nowMs: nowMs) }
    }

    private func finish(nowMs: Int64) {
        sample(nowMs: nowMs)
        done = true
        // timed runs stop at n seconds; a late tick must not shave the wpm
        let secs = Double(nowMs - startMs) / 1000
        let seconds = mode.kind == .time ? min(secs, Double(mode.n)) : secs
        scoredSeconds = seconds
        let scored = typed.enumerated().filter { !$0.element.isEmpty || $0.offset < typed.count - 1 }.map(\.element)
        consistency = consistencyScore((0..<Int(seconds)).map { perSec[$0] ?? 0 }) // whole seconds only
        result = stats(typed: scored, target: target, seconds: seconds)
    }

    private func pick(_ k: Int) -> [String] {
        (0..<k).map { _ in pool[dice.int(pool.count)] }.map { punct ? decorate($0) : $0 }
    }

    private func decorate(_ word: String) -> String {
        let r = dice.double()
        if r < 0.04 { return String(dice.int(1000)) } // numbers stay rare
        let w = r < 0.16 ? word.prefix(1).uppercased() + word.dropFirst() : word
        let e = dice.double()
        if e < 0.04 && list.lang == .en { return w + "'s" } // English only
        if e < 0.07 { return w + "-" + pool[dice.int(pool.count)] }
        return w + (e < 0.17 ? "." : e < 0.27 ? "," : e < 0.30 ? "?" : e < 0.32 ? "!" : "")
    }
}

/// Per-device key/value storage; the app uses UserDefaults.
protocol Store {
    func get(_ key: String) -> String?
    func put(_ key: String, _ value: String)
}

func runs(_ store: Store) -> [Int] {
    (store.get("runs") ?? "").split(separator: ",").compactMap { Int($0) }
}

/// Saves a finished run and returns the best wpm for its mode and word list. Keeps the last 30 runs for the sparkline.
@discardableResult
func recordRun(_ store: Store, _ mode: Mode, _ wpm: Int, list: WordList = WordList()) -> Int {
    let key = list.key(mode), best = max(Int(store.get(key) ?? "") ?? 0, wpm)
    store.put(key, String(best))
    store.put("runs", (runs(store) + [wpm]).suffix(30).map(String.init).joined(separator: ","))
    return best
}

/// Missed keys across runs, saved as "e:4,t:2". Feeds the Progress pane; letters only.
func savedMisses(_ store: Store) -> [String: Int] {
    var out: [String: Int] = [:]
    for pair in (store.get("misses") ?? "").split(separator: ",") {
        let kv = pair.split(separator: ":"); if kv.count == 2, let n = Int(kv[1]) { out[String(kv[0])] = n }
    }
    return out
}

func addMisses(_ store: Store, _ run: [String: Int]) {
    var all = savedMisses(store)
    for (k, v) in run where k.count == 1 && k.first!.isLetter { all[k, default: 0] += v }
    store.put("misses", all.map { "\($0.key):\($0.value)" }.sorted().joined(separator: ","))
    store.put("count", String((Int(store.get("count") ?? "") ?? 0) + 1))
}
