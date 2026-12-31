#if os(iOS)
import Foundation

/// What the watch shows: your last run, a best per mode, your average, and with Pro the keys you miss.
func sendToWatch(_ store: Store) {
    let recent = runs(store), list = WordList(saved: store.get("list") ?? "")
    var rows: [[String: String]] = []
    if let last = recent.last { rows.append(["title": "\(last) wpm", "detail": "Last run"]) }
    for m in modes {
        guard let best = Int(store.get(list.key(m)) ?? "") else { continue }
        rows.append(["title": "\(best) wpm", "detail": "Best, " + (m.kind == .time ? "\(m.n) seconds" : m.label)])
    }
    let slow = topMisses(savedMisses(store))
    if ProStore.lastKnown, !slow.isEmpty {
        rows.append(["title": slow.map(\.key).joined(separator: "  "), "detail": "Keys you miss most"])
    }
    let average = recent.isEmpty ? "" : "Average \(recent.reduce(0, +) / recent.count) wpm"
    WatchLink.shared.send(summary: average, rows: rows)
}
#endif
