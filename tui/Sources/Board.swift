import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking // URLSession on Linux
#endif

// `keyrate board [mode] [week]`: reads one leaderboard from worker/index.js. It only reads: nothing about your runs
// is sent, and adding one takes an account, which the terminal app does not have.
// Switched off until the privacy policy covers leaderboards: see docs/LEADERBOARDS-PRIVACY-DRAFT.md.
let boardsOn = false

private struct Board: Decodable {
    struct Row: Decodable { let wpm: Int; let acc: Int }
    let top: [Row]
    let ends: Double
}

private func fail(_ message: String) -> Never {
    FileHandle.standardError.write("keyrate: \(message)\n".data(using: .utf8)!)
    exit(1)
}

func showBoard(_ args: [String]) {
    guard boardsOn else { fail("leaderboards are not open yet") }
    var mode = modes[2], span = "day"
    for a in args {
        if a == "week" { span = "week" }
        else if let m = modes.first(where: { $0.kind != .drill && ($0.label == a || $0.label == "\(a) words") }) { mode = m }
        else { fail("no leaderboard for \(a) (try 15, 30, 60, 25, 50 or quote, then week)") }
    }
    let id = mode.kind == .quote ? "quote:1" : "\(mode.kind):\(mode.n)"
    var req = URLRequest(url: URL(string: "https://keyrate.jaybulb.com/board?span=\(span)&mode=\(id)")!, cachePolicy: .reloadIgnoringLocalCacheData)
    req.setValue("Keyrate", forHTTPHeaderField: "User-Agent")
    var data: Data?, code = 0
    let done = DispatchSemaphore(value: 0)
    URLSession.shared.dataTask(with: req) { d, res, _ in
        data = d
        code = (res as? HTTPURLResponse)?.statusCode ?? 0
        done.signal()
    }.resume()
    done.wait()
    if code == 404 { fail("leaderboards are not open yet") }
    guard code == 200, let data, let board = try? JSONDecoder().decode(Board.self, from: data) else {
        fail("could not load the leaderboard, try again later")
    }
    let until = DateFormatter()
    until.dateFormat = "EEEE HH:mm"
    print("\(span == "week" ? "This week" : "Today"), \(mode.kind == .time ? "\(mode.n) seconds" : mode.label)")
    if board.top.isEmpty { print("No runs yet.") }
    for (i, r) in board.top.enumerated() { print("\(i + 1). \(r.wpm) wpm  \(r.acc)%") }
    print("Starts over \(until.string(from: Date(timeIntervalSince1970: board.ends / 1000))).")
}
