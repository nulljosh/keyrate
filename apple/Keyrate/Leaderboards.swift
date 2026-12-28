import SwiftUI

/// Daily and weekly leaderboards per mode. The server is worker/index.js, the web twin web/leaderboards/index.html.
/// Switched off until the privacy policy covers them: see docs/LEADERBOARDS-PRIVACY-DRAFT.md.
enum Leaderboards {
    static let on = false
    static let modes = [("time:15", "15 seconds"), ("time:30", "30 seconds"), ("time:60", "60 seconds"),
                        ("words:25", "25 words"), ("words:50", "50 words"), ("quote:1", "Quote")]

    struct Run: Encodable { let mode: String; let wpm: Int; let acc: Int }

    private static func day(_ now: Date) -> Int { Int(now.timeIntervalSince1970) / 86400 } // UTC, like the boards

    /// Today's fastest run in a mode, kept on this device as "day:wpm:acc".
    static func best(_ store: Store, _ mode: String, now: Date = Date()) -> Run? {
        let p = (store.get("today:" + mode) ?? "").split(separator: ":").compactMap { Int($0) }
        return p.count == 3 && p[0] == day(now) ? Run(mode: mode, wpm: p[1], acc: p[2]) : nil
    }

    /// Only English tests with the 1k word list count, and drill is not on the boards.
    static func record(_ store: Store, _ mode: Mode, wpm: Int, acc: Int, list: WordList, now: Date = Date()) {
        let id = mode.kind == .quote ? "quote:1" : "\(mode.kind):\(mode.n)"
        guard on, list == WordList(), modes.contains(where: { $0.0 == id }), wpm > (best(store, id, now: now)?.wpm ?? 0) else { return }
        store.put("today:" + id, "\(day(now)):\(wpm):\(acc)")
    }
}

/// One board at a time: today or this week, one mode. A run is only sent when you press the button.
struct LeaderboardCard: View {
    let p: Palette
    @ObservedObject private var account = Account.shared
    @State private var span = "day"
    @State private var mode = "time:60"
    @State private var board: Board?
    @State private var status = "Loading."
    @State private var sending = false
    @State private var sent = 0 // bumped after a run is added, to load the board again

    init(p: Palette) { self.p = p } // the private state would make the built-in init private to this file

    private struct Board: Decodable {
        struct Row: Decodable { let wpm: Int; let acc: Int; let you: Bool }
        let top: [Row]
        let rank: Int?
        let ends: Double
    }

    var body: some View {
        VStack(spacing: 12) {
            Picker("Day or week", selection: $span) {
                Text("Today").tag("day")
                Text("This week").tag("week")
            }
            .pickerStyle(.segmented).labelsHidden().frame(maxWidth: 280)
            Picker("Test mode", selection: $mode) {
                ForEach(Leaderboards.modes, id: \.0) { Text($0.1).tag($0.0) }
            }
            .pickerStyle(.menu).labelsHidden().tint(p.text).fixedSize()
            Text(status).font(.subheadline).foregroundStyle(p.dim)
            if let board {
                ForEach(board.top.indices, id: \.self) { i in
                    let r = board.top[i]
                    HStack {
                        Text("\(i + 1)").frame(width: 32, alignment: .leading)
                        Text("\(r.wpm) wpm")
                        Spacer()
                        Text("\(r.acc)%")
                        Text(r.you ? "You" : "").frame(width: 36, alignment: .trailing)
                    }
                    .font(.system(.subheadline, weight: r.you ? .semibold : .regular)).foregroundStyle(p.text).monospacedDigit()
                    .accessibilityElement(children: .combine)
                }
                mine(board)
            }
        }
        .task(id: "\(span) \(mode) \(sent) \(account.email ?? "")") { await load() }
    }

    @ViewBuilder private func mine(_ board: Board) -> some View {
        let best = Leaderboards.best(DefaultsStore(), mode)
        Group {
            if account.email == nil { Text("Log in under Settings to add your run.") }
            else if let best {
                if let row = board.top.first(where: \.you), row.wpm >= best.wpm { Text("Your best run is on this leaderboard.") }
                else {
                    Text("Your best run today: \(best.wpm) words per minute, \(best.acc)% accuracy.")
                    Button("Add my run") { Task { await add(best) } }.buttonStyle(.borderedProminent).disabled(sending)
                    Text("Adding a run puts it on today's and this week's leaderboards. Other people see your speed and accuracy, not your email address.")
                }
            } else { Text("Finish a run in this mode today, then come back to add it. Only English tests with the 1k word list count.") }
        }
        .font(.footnote).foregroundStyle(p.dim).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
    }

    private func request(_ query: String) async -> URLRequest {
        var req = URLRequest(url: URL(string: "https://keyrate.jaybulb.com/board" + query)!, cachePolicy: .reloadIgnoringLocalCacheData)
        req.setValue("Keyrate", forHTTPHeaderField: "User-Agent")
        if let token = await account.freshToken() { req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        return req
    }

    private func load() async {
        board = nil; status = "Loading."
        do {
            let (data, res) = try await URLSession.shared.data(for: request("?span=\(span)&mode=\(mode)"))
            if Task.isCancelled { return } // another board was picked meanwhile
            let code = (res as? HTTPURLResponse)?.statusCode ?? 0
            guard code == 200, let b = try? JSONDecoder().decode(Board.self, from: data) else {
                status = code == 404 ? "Leaderboards are not open yet." : "Could not load the leaderboard. Try again later."
                return
            }
            let until = Date(timeIntervalSince1970: b.ends / 1000).formatted(.dateTime.weekday(.wide).hour().minute())
            status = (b.top.isEmpty ? "No runs yet. " : "") + (b.rank.map { "You are number \($0). " } ?? "") + "Starts over \(until)."
            board = b
        } catch {
            if !Task.isCancelled { status = "Could not load the leaderboard. Check your connection and try again." }
        }
    }

    private func add(_ run: Leaderboards.Run) async {
        sending = true; defer { sending = false }
        do {
            var req = await request("")
            req.httpMethod = "POST"
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try JSONEncoder().encode(run)
            let (_, res) = try await URLSession.shared.data(for: req)
            let code = (res as? HTTPURLResponse)?.statusCode ?? 0
            if code == 204 { sent += 1 }
            else { status = code == 401 ? "Log out and log in again under Settings, then add your run." : "Your run was not added. Try again later." }
        } catch { status = "Your run was not added. Check your connection and try again." }
    }
}
