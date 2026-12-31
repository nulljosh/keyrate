import Charts
import SwiftUI

/// Progress: what this device has saved, drawn in Keyrate's palette and laid out to the window. Stat tiles, the trend
/// of recent runs, a best per mode, and (Keyrate Pro) a heat keyboard of the keys you miss.
struct ProgressScreen: View {
    @ObservedObject private var pro = ProStore.shared
    private let p = Palette.system
    private let store = DefaultsStore()

    var body: some View {
        let recent = runs(store), misses = savedMisses(store)
        let tests = max(Int(store.get("count") ?? "") ?? 0, recent.count) // older builds counted runs without misses
        let list = WordList(saved: store.get("list") ?? "") // bests are kept per language and list size
        let bests = modes.compactMap { m in Int(store.get(list.key(m)) ?? "").map { (m, $0) } }
        GeometryReader { geo in
            ScrollView {
                VStack(alignment: .leading, spacing: 32) {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: geo.size.width < 520 ? 1 : 3), spacing: 12) { // three tiles share the row
                        tile("Best", bests.map(\.1).max().map { "\($0)" } ?? "–", unit: "wpm")
                        tile(recent.isEmpty ? "Average" : "Average, last \(recent.count)", recent.isEmpty ? "–" : "\(recent.reduce(0, +) / recent.count)", unit: "wpm")
                        tile("Tests", "\(tests)", unit: nil)
                    }
                    section("Recent runs") {
                        Group {
                            if recent.count >= 2 { trend(recent).frame(height: 140) }
                            else { empty("Two runs and your trend shows up here.") }
                        }
                        .padding(20).frame(maxWidth: .infinity).background(Palette.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    section(list == WordList() ? "Best per mode" : "Best per mode, \(list.name)") {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 116), spacing: 12)], spacing: 12) { // all seven modes on one row when wide
                            ForEach(modes.indices, id: \.self) { i in
                                let m = modes[i], v = Int(store.get(list.key(m)) ?? "")
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(m.kind == .time ? "\(m.n) seconds" : m.label).font(.footnote).foregroundStyle(p.dim)
                                    Text(v.map { "\($0) wpm" } ?? "not yet").font(.system(.title3, weight: v == nil ? .regular : .semibold))
                                        .foregroundStyle(v == nil ? p.dim : p.text).monospacedDigit()
                                }
                                .frame(maxWidth: .infinity, alignment: .leading).padding(16)
                                .background(Palette.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            }
                        }
                    }
                    if Leaderboards.on {
                        section("Leaderboards") {
                            LeaderboardCard(p: p)
                                .padding(20).frame(maxWidth: .infinity).background(Palette.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                    }
                    section("Keys you miss") {
                        VStack(spacing: 16) {
                            if !pro.isPro {
                                empty("Every key you miss, across all your runs, is part of Keyrate Pro.")
                                ProRow().buttonStyle(.borderedProminent).controlSize(.large)
                            } else if misses.isEmpty { empty("Finish a run and the keys you miss light up here.") }
                            else { heat(misses, width: min(geo.size.width - 120, 640)) }
                        }
                        .padding(20).frame(maxWidth: .infinity).background(Palette.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                }
                .frame(maxWidth: 960)
                .padding(.horizontal, max(24, geo.size.width * 0.06))
                .padding(.vertical, 24)
                .frame(maxWidth: .infinity)
            }
        }
        .background(Palette.grouped.ignoresSafeArea())
        #if os(iOS)
        .navigationTitle("Progress")
        #endif
    }

    private func section<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.system(.title3, weight: .semibold)).accessibilityAddTraits(.isHeader)
            content()
        }
    }

    private func tile(_ label: String, _ value: String, unit: String?) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.footnote).foregroundStyle(p.dim)
            HStack(alignment: .lastTextBaseline, spacing: 8) {
                Text(value).font(.system(.largeTitle, weight: .semibold)).foregroundStyle(p.text).monospacedDigit()
                if let unit { Text(unit).font(.subheadline).foregroundStyle(p.dim) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(20)
        .background(Palette.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func empty(_ text: String) -> some View {
        Text(text).font(.subheadline).foregroundStyle(p.dim).frame(maxWidth: .infinity, minHeight: 60)
    }

    // One mark each, with the types spelled out: in one expression the compiler gives up on them.
    private func area(_ run: Int, _ low: Double, _ wpm: Double) -> AreaMark {
        AreaMark(x: .value("Run", run), yStart: .value("Low", low), yEnd: .value("Words per minute", wpm))
    }
    private func line(_ run: Int, _ wpm: Double) -> LineMark { LineMark(x: .value("Run", run), y: .value("Words per minute", wpm)) }
    private func dot(_ run: Int, _ wpm: Double) -> PointMark { PointMark(x: .value("Run", run), y: .value("Words per minute", wpm)) }

    /// The last runs as a system chart; the newest run is the dot.
    private func trend(_ r: [Int]) -> some View {
        let low = Double(r.min() ?? 0) * 0.85, high = Double(max(r.max() ?? 1, 1))
        let fade = LinearGradient(colors: [p.bad.opacity(0.22), p.bad.opacity(0)], startPoint: .top, endPoint: .bottom)
        return Chart {
            ForEach(r.indices, id: \.self) { (i: Int) in area(i + 1, low, Double(r[i])).foregroundStyle(fade) }
            ForEach(r.indices, id: \.self) { (i: Int) in line(i + 1, Double(r[i])).foregroundStyle(p.bad) }
            if let last = r.last { dot(r.count, Double(last)).foregroundStyle(p.bad) }
        }
        .chartYScale(domain: low...max(high, low + 1))
        .chartXScale(domain: 1...max(r.count, 2))
        .chartXAxis(.hidden)
        .accessibilityLabel("Words per minute over your last \(r.count) runs, latest \(r.last ?? 0)")
    }

    /// Every letter key, shaded by how often you miss it; the five worst are solid blue.
    private func heat(_ misses: [String: Int], width: CGFloat) -> some View {
        let most = Double(misses.values.max() ?? 1), worst = Set(misses.sorted { $0.value > $1.value }.prefix(5).map(\.key))
        let k = min(max((width - 9 * 6) / 10, 28), 52)
        return VStack(spacing: 6) {
            ForEach(Array(["qwertyuiop", "asdfghjkl", "zxcvbnm"].enumerated()), id: \.offset) { _, row in
                HStack(spacing: 6) {
                    ForEach(row.map(String.init), id: \.self) { key in
                        let n = misses[key] ?? 0, hot = worst.contains(key)
                        let ink: Color = hot ? .white : n > 0 ? p.text : p.dim
                        let fill: Color = hot ? p.bad : n > 0 ? p.bad.opacity(0.1 + 0.35 * Double(n) / most) : p.chip
                        Text(key).font(.system(size: k * 0.38, weight: hot ? .semibold : .regular))
                            .foregroundStyle(ink)
                            .frame(width: k, height: k)
                            .background(fill, in: RoundedRectangle(cornerRadius: k * 0.18, style: .continuous))
                    }
                }
            }
            Text(worst.isEmpty ? "" : "Missed most: " + misses.sorted { $0.value > $1.value }.prefix(5).map { "\($0.key) \($0.value)×" }.joined(separator: "  ·  "))
                .font(.footnote).foregroundStyle(p.dim).padding(.top, 8)
        }
        .accessibilityElement().accessibilityLabel("Keys you miss most: " + misses.sorted { $0.value > $1.value }.prefix(5).map(\.key).joined(separator: ", "))
    }
}
