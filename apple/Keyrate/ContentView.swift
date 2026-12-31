import SwiftUI
#if os(iOS)
import GameController
#endif

/// The system's own colours, so the app follows light, dark and Increase Contrast by itself. Blue marks a miss.
struct Palette {
    // dim is small text, word is the large upcoming words (3:1 needed)
    let bg, text, dim, word, chip, bad, hi: Color
    #if os(iOS)
    private static let back = Color(uiColor: .systemBackground)
    /// Progress sits on the grouped grey with its cards on top, like Settings.
    static let grouped = Color(uiColor: .systemGroupedBackground), card = Color(uiColor: .secondarySystemGroupedBackground)
    #else
    private static let back = Color(nsColor: .textBackgroundColor) // white or near black: the window grey dims the words
    static let grouped = back, card = Color.primary.opacity(0.06)
    #endif
    static let system = Palette(bg: back, text: .primary, dim: .secondary, word: .primary.opacity(0.5),
                                chip: .primary.opacity(0.06), bad: .blue, hi: .primary.opacity(0.14))
}

struct DefaultsStore: Store {
    func get(_ key: String) -> String? { UserDefaults.standard.string(forKey: key) }
    func put(_ key: String, _ value: String) { UserDefaults.standard.set(value, forKey: key) }
}



struct ContentView: View {
    @ObservedObject private var pro = ProStore.shared
    @State private var mode = modes[2]
    @State private var punct = false
    /// The language and list size, picked in Settings.
    @AppStorage("list") private var savedList = ""
    @State private var session = Session(mode: modes[2], list: WordList(saved: DefaultsStore().get("list") ?? ""))
    @State private var input = ""
    @State private var best = 0
    @State private var lastQuote: String?
    @State private var clock = 0 // bumped on every tick so the countdown redraws
    @FocusState private var focus: Bool
    private let store = DefaultsStore()
    @Environment(\.scenePhase) private var phase
    /// The countdown ticks only during a run in a window on screen; nothing runs in the background.
    private var ticking: Bool { session.started && !session.done && phase == .active }

    private let p = Palette.system
    /// False while another tab is up, so a restart there never raises the keyboard.
    @State private var onScreen = true
    /// Follows Dynamic Type (and the Mac's text size), capped so three lines of words still fit the window.
    @ScaledMetric(relativeTo: .title2) private var typeScale: CGFloat = 1
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var sizeClass
    /// iPad (regular width) fills the 832 point column with Mac sized words; iPhone keeps them smaller.
    private var wordSize: CGFloat { (sizeClass == .regular ? 28 : 22) * min(typeScale, 1.6) }
    #else
    /// Words grow with the window: 22 pt in a small window up to 40 pt on a big screen, times the text size setting.
    private var wordSize: CGFloat { min(max(area.width / 36, 22), 40) * min(typeScale, 1.6) }
    #endif
    /// The window's content size, measured below, so the test scales and centres in any window.
    @State private var area = CGSize(width: 980, height: 720)
    /// Tab and Return work everywhere except iOS 16, where only the restart button does.
    private var keyHints: Bool {
        #if os(iOS)
        if #available(iOS 17, *) { return true } else { return false }
        #else
        return true
        #endif
    }
    private var nowMs: Int64 { Int64(ProcessInfo.processInfo.systemUptime * 1000) + 1 } // never 0, Session reads 0 as "not started"

    /// After an update, a What's New sheet shows once. A first launch gets the splash instead (RootView).
    private static let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    private static let seen = UserDefaults.standard.string(forKey: "seenVersion")
    @State private var whatsNew = seen != nil && seen != version

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                Text(counter).font(.title3).foregroundStyle(p.dim).monospacedDigit()
                wordsView
                TextField("", text: $input)
                    .textFieldStyle(.plain)
                    .focused($focus)
                    .frame(width: 1, height: 1).opacity(0.01)
                    .foregroundStyle(.clear).tint(.clear) // no stray caret dot under the words
                    .accessibilityLabel("Type the words shown")
                    .autocorrectionDisabled()
                    #if os(iOS)
                    .textInputAutocapitalization(.never)
                    #endif
                    .onChange(of: input) { typed in
                        // Smart punctuation is separate from autocorrect: the iPhone keyboard can send ’ where the words have '
                        let new = typed.replacingOccurrences(of: "[‘’]", with: "'", options: .regularExpression)
                        if session.list.lang != .en && deadKey(new, after: session.text) { return }
                        if new != session.text { session.setText(new, nowMs: nowMs) }
                        if input != session.text { input = session.text } // a refused edit puts the old text back
                        clock += 1
                    }
                    .modifier(KeyHandlers(tab: { restart() }, enter: { if session.done { restart(); return true }; return false }))
                if let r = session.result { resultView(r) } else {
                    Text(focus ? (keyHints ? "Start typing. Tab restarts." : "Start typing.") : "Tap the words to type.").font(.subheadline).foregroundStyle(p.dim)
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, minHeight: max(area.height - 32, 320)) // centred between the bars
        }
        .modifier(TestBar(mode: modeChoice, punct: punctChoice, title: modeName(mode), restart: restart, done: { focus = false }))
        .background { // Cmd-1 to Cmd-7 pick a mode
            ForEach(modes.indices, id: \.self) { i in
                Button(modeName(modes[i])) { pick(modes[i]) }.keyboardShortcut(KeyEquivalent(Character("\(i + 1)")), modifiers: .command)
            }
            .opacity(0).frame(width: 0, height: 0).accessibilityHidden(true)
        }
        .background(GeometryReader { g in Color.clear.onAppear { area = g.size }.onChange(of: g.size) { area = $0 } })
        .background(p.bg.ignoresSafeArea())
        .onAppear { onScreen = true; UserDefaults.standard.set(Self.version, forKey: "seenVersion") }
        .onDisappear { onScreen = false }
        .sheet(isPresented: $whatsNew) { WhatsNew(version: Self.version) }
        .task {
            try? await Task.sleep(for: .milliseconds(300)); focus = true // the field is not focusable until the window is up
            #if os(iOS)
            sendToWatch(store) // after the focus, so starting the watch session cannot get in its way
            #endif
        }
        #if DEBUG
        .onAppear(perform: shot)
        #endif
        .task(id: ticking) {
            while ticking, !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
                session.tick(nowMs: nowMs); clock += 1
            }
        }
        .onChange(of: session.done) { done in
            if done, let r = session.result {
                #if os(iOS)
                if GCKeyboard.coalesced == nil { focus = false } // the on-screen keyboard would cover the result
                #endif
                best = session.pasted ? Int(store.get(session.list.key(mode)) ?? "") ?? 0 : recordRun(store, mode, r.wpm, list: session.list)
                if !session.pasted {
                    addMisses(store, session.misses)
                    Leaderboards.record(store, mode, wpm: r.wpm, acc: r.accuracy, list: session.list)
                }
                #if os(iOS)
                sendToWatch(store)
                #endif
            }
        }
        .onChange(of: savedList) { _ in restart() } // changed in the Mac's Settings window while the test is up
    }

    private var counter: String {
        _ = clock
        if session.done { return session.elapsed }
        if mode.kind == .time { return String(session.remaining(nowMs: nowMs)) }
        return "\(min(session.typed.count - 1, session.total))/\(session.total)"
    }

    private var wordsView: some View {
        Flow(hSpacing: wordSize * 0.3, vSpacing: wordSize * 0.35, window: (session.typed.count - 1, 3)) {
            ForEach(session.target.indices, id: \.self) { k in
                Text(attributed(k)).font(.system(size: wordSize)).fixedSize()
            }
        }
        .frame(maxWidth: min(max(area.width * 0.82, 320), 1200))
        .clipped()
        .opacity(session.done || !focus ? 0.35 : 1)
        .contentShape(Rectangle())
        .onTapGesture { focus = true }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Words to type")
        .accessibilityValue(session.target.dropFirst(session.typed.count - 1).joined(separator: " ")) // from the current word on
    }

    private func attributed(_ k: Int) -> AttributedString {
        let t = Array(session.target[k])
        let ty = k < session.typed.count ? Array(session.typed[k]) : []
        let cur = session.typed.count - 1
        let wrongDone = k < cur && ty != t
        var out = AttributedString()
        for c in 0..<max(t.count, ty.count) {
            var s = AttributedString(String(c >= t.count ? ty[c] : t[c]))
            s.foregroundColor = c >= t.count ? p.bad.opacity(0.6) : c < ty.count ? (ty[c] == t[c] ? p.text : p.bad) : p.word
            if wrongDone { s.underlineStyle = .single }
            if k == cur && c == ty.count { s.backgroundColor = p.hi }
            out += s
        }
        if k == cur && ty.count >= t.count { // the space after the word is where the caret sits once it is complete
            var s = AttributedString(" ")
            s.backgroundColor = p.hi
            out += s
        }
        return out
    }

    private var modeChoice: Binding<Int> { Binding(get: { modes.firstIndex(of: mode) ?? 2 }, set: { pick(modes[$0]) }) }
    private var punctChoice: Binding<Bool> { Binding(get: { punct }, set: { punct = $0; restart() }) }

    private func resultView(_ r: Stats) -> some View {
        VStack(spacing: 16) {
            resultNumbers(r).accessibilityElement(children: .combine)
            Button("Next test", action: restart).buttonStyle(.borderedProminent).controlSize(.large)
            if keyHints { Text("Enter restarts.").font(.footnote).foregroundStyle(p.dim) }
        }
    }

    private func resultNumbers(_ r: Stats) -> some View {
        VStack(spacing: 12) {
            HStack(alignment: .lastTextBaseline, spacing: 8) {
                Text("\(r.wpm)").font(.system(size: wordSize * 2.5, weight: .semibold)).foregroundStyle(p.text)
                Text("wpm").font(.callout).foregroundStyle(p.dim)
            }
            ViewThatFits(in: .horizontal) { // large text moves the five numbers onto two rows
                HStack(spacing: 24) { speedStats(r); typedStats(r) }
                VStack(spacing: 12) {
                    HStack(spacing: 24) { speedStats(r) }
                    HStack(spacing: 24) { typedStats(r) }
                }
            }
            sparkline(session.curve, height: 64, floor: Int(Double(session.curve.min() ?? 0) * 0.8)).accessibilityLabel("Words per minute over the run")
            keyboard(topMisses(session.misses))
            Text("best \(best) wpm · \(mode.kind == .time ? "\(mode.n)s" : mode.label)\(session.list == WordList() ? "" : " · \(session.list.name)")").font(.subheadline).foregroundStyle(p.dim)
            sparkline(runs(store))
        }
    }

    @ViewBuilder private func speedStats(_ r: Stats) -> some View {
        stat("accuracy", "\(r.accuracy)%")
        stat("keys", "\(session.keyAccuracy)%")
        stat("raw", "\(r.raw)")
    }

    @ViewBuilder private func typedStats(_ r: Stats) -> some View {
        stat("chars", "\(r.correct)/\(r.wrong)")
        stat("consistency", "\(session.consistency)%")
    }

    private func stat(_ label: String, _ value: String) -> some View {
        VStack(spacing: 4) {
            Text(label).font(.caption).foregroundStyle(p.dim)
            Text(value).font(.title3).foregroundStyle(p.text)
        }
    }

    /// The result keyboard: the five keys missed most lit, the count in words below it. Letters and the space bar are
    /// drawn; a missed comma or digit only shows in the line.
    private func keyboard(_ top: [(key: String, count: Int)]) -> some View {
        let lit = Set(top.map(\.key))
        return VStack(spacing: 8) {
            if !top.isEmpty {
                VStack(spacing: 3) {
                    ForEach(keyRows, id: \.self) { row in
                        HStack(spacing: 3) {
                            ForEach(row.map(String.init), id: \.self) { k in
                                Text(k == " " ? "space" : k)
                                    .font(.system(.footnote, weight: lit.contains(k) ? .semibold : .regular))
                                    .foregroundStyle(lit.contains(k) ? .white : p.dim)
                                    .frame(width: k == " " ? 160 : 30, height: 30)
                                    .background(lit.contains(k) ? p.bad : p.chip, in: RoundedRectangle(cornerRadius: 6))
                            }
                        }
                    }
                }
                .dynamicTypeSize(...DynamicTypeSize.xLarge) // the letters sit in 30 point keys
                .accessibilityHidden(true)
            }
            Text(missedLine(top)).font(.subheadline).foregroundStyle(p.dim)
        }
    }

    /// A line through the values. `floor` lifts the bottom of the scale off zero, so a run's small swings show.
    @ViewBuilder private func sparkline(_ r: [Int], height: CGFloat = 40, floor: Int = 0) -> some View {
        if r.count >= 2 {
            let top = CGFloat(max((r.max() ?? 1) - floor, 1))
            Path { path in
                for (i, v) in r.enumerated() {
                    let pt = CGPoint(x: 2 + CGFloat(i) / CGFloat(r.count - 1) * 236, y: height - 2 - CGFloat(v - floor) / top * (height - 4))
                    i == 0 ? path.move(to: pt) : path.addLine(to: pt)
                }
            }
            .stroke(p.text, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
            .frame(width: 240, height: height)
        }
    }

    #if DEBUG
    /// Store screenshots without a demo account or a hand on the keyboard: `-shot typing` stops seven words into a
    /// 25 word run, `-shot result` finishes it. The run is typed one character at a time at about 85 wpm, with a few
    /// typos fixed, through the same setText the keyboard uses.
    private func shot() {
        guard let kind = UserDefaults.standard.string(forKey: "shot") else { return }
        #if os(macOS)
        NSApp.windows.first?.setFrame(NSRect(x: 0, y: 0, width: 1440, height: 900), display: true) // 2880x1800 store size at 2x
        #endif
        mode = modes[3]
        session = Session(mode: mode, dice: .seeded(4))
        var text = "", ms: Int64 = 1
        func type(_ s: String) { for ch in s { text.append(ch); ms += 140; session.setText(text, nowMs: ms) } }
        func erase() { text.removeLast(); ms += 140; session.setText(text, nowMs: ms) }
        let count = kind == "result" ? session.target.count : 7
        for (i, w) in session.target.prefix(count).enumerated() {
            if i % 4 == 2, let first = w.first { type(first == "e" ? "r" : "e"); erase() } // a slip, fixed: the keyboard lights the key
            type(w)
            if i < count - 1 || kind != "result" { type(" ") }
        }
        input = session.text
        // The result reads better without the keyboard over it; the launch task focuses the field at 300 ms.
        if kind == "result" { Task { try? await Task.sleep(for: .milliseconds(800)); focus = false } }
    }
    #endif

    /// Drill is Keyrate Pro; every other mode is free.
    private func pick(_ m: Mode) {
        if m.kind == .drill && !pro.isPro { pro.showingPlans = true; return }
        mode = m; restart()
    }

    private func restart() {
        // drill: words built from the five keys you miss most on this device
        let weak = savedMisses(store).sorted { $0.value > $1.value }.prefix(5).map(\.key)
        let list = WordList(saved: savedList)
        session = Session(mode: mode, list: list, punct: punct, avoid: lastQuote, pool: mode.kind == .drill ? drillPool(list.all, weak: weak) : nil)
        if mode.kind == .quote { lastQuote = session.target.joined(separator: " ") }
        input = ""
        best = 0
        focus = onScreen
    }
}

private func modeName(_ m: Mode) -> String {
    switch m.kind {
    case .time: return "\(m.n) seconds"
    case .words: return "\(m.n) words"
    case .quote: return "Quote"
    case .drill: return "Drill"
    }
}

/// The test's controls, in the system's bars: a menu under the title on iPhone and iPad, a segmented control in the
/// Mac's toolbar. Numbers and symbols only; every one has a spoken name.
private struct TestBar: ViewModifier {
    @Binding var mode: Int
    @Binding var punct: Bool
    let title: String
    let restart: () -> Void
    let done: () -> Void

    func body(content: Content) -> some View {
        #if os(macOS)
        content.toolbar {
            ToolbarItem(placement: .principal) {
                Picker("Test", selection: $mode) {
                    ForEach(modes.indices, id: \.self) { i in segment(modes[i]).tag(i) }
                }
                .pickerStyle(.segmented).help("Test length, Cmd-1 to Cmd-7")
            }
            ToolbarItemGroup(placement: .primaryAction) {
                punctToggle
                restartButton.keyboardShortcut("r", modifiers: .command)
            }
        }
        #else
        content
            .scrollDismissesKeyboard(.interactively)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) { punctToggle }
                ToolbarItem(placement: .principal) {
                    Menu {
                        Picker("Test", selection: $mode) {
                            ForEach(modes.indices, id: \.self) { i in Text(modeName(modes[i])).tag(i) }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text(title).font(.headline)
                            Image(systemName: "chevron.down").font(.caption2.weight(.bold)).accessibilityHidden(true)
                        }
                        .foregroundStyle(.primary).frame(minHeight: 44)
                    }
                    .accessibilityIdentifier("mode")
                    .accessibilityLabel(title)
                }
                ToolbarItem(placement: .navigationBarTrailing) { restartButton }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done", action: done)
                }
            }
        #endif
    }

    private var punctToggle: some View {
        Toggle(isOn: $punct) { Label("Punctuation and numbers", systemImage: "exclamationmark.questionmark") }
            .toggleStyle(.button).help("Punctuation and numbers")
    }

    private var restartButton: some View {
        Button(action: restart) { Label("Restart", systemImage: "arrow.clockwise") }.help("Restart")
    }

    #if os(macOS)
    @ViewBuilder private func segment(_ m: Mode) -> some View {
        switch m.kind {
        case .time: Text("\(m.n)s").accessibilityLabel(modeName(m))
        case .words: Text("\(m.n)w").accessibilityLabel(modeName(m))
        case .quote: Image(systemName: "text.quote").accessibilityLabel("Quote")
        case .drill: Image(systemName: "scope").accessibilityLabel("Drill")
        }
    }
    #endif
}

/// Tab restarts, Return restarts after a result. onKeyPress needs macOS 14 / iOS 17; on macOS 13 an AppKit key
/// monitor does the same job. iOS 16 relies on the restart button (a hardware keyboard there is rare).
private struct KeyHandlers: ViewModifier {
    let tab: () -> Void
    let enter: () -> Bool
    func body(content: Content) -> some View {
        if #available(iOS 17, macOS 14, *) {
            content
                .onKeyPress(.tab) { tab(); return .handled }
                .onKeyPress(.return) { enter() ? .handled : .ignored }
        } else {
            #if os(macOS)
            content.background(KeyMonitor(tab: tab, enter: enter))
            #else
            content
            #endif
        }
    }
}

#if os(macOS)
import AppKit
private struct KeyMonitor: NSViewRepresentable {
    let tab: () -> Void
    let enter: () -> Bool
    /// Holds the latest closures and the view, so the monitor acts only for its own window (not Settings or a
    /// second test window) and never on a stale copy of the closures.
    final class Coordinator { var monitor: Any?; weak var view: NSView?; var tab: () -> Void = {}; var enter: () -> Bool = { false } }
    func makeCoordinator() -> Coordinator { Coordinator() }
    func makeNSView(context: Context) -> NSView {
        let v = NSView(), c = context.coordinator
        c.view = v; c.tab = tab; c.enter = enter
        c.monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak c] e in
            guard let c, let w = c.view?.window, e.window === w else { return e }
            let plain = e.modifierFlags.intersection([.shift, .command, .option, .control]).isEmpty
            switch e.keyCode {
            case 48 where plain: c.tab(); return nil          // Tab
            case 36, 76: return c.enter() ? nil : e           // Return, keypad Enter
            default: return e
            }
        }
        return v
    }
    func updateNSView(_ nsView: NSView, context: Context) { context.coordinator.tab = tab; context.coordinator.enter = enter }
    static func dismantleNSView(_ nsView: NSView, coordinator: Coordinator) {
        if let m = coordinator.monitor { NSEvent.removeMonitor(m) }
    }
}
#endif

/// Shown once after an update. Plain, like Apple's own: a title, three lines, one button.
struct WhatsNew: View {
    let version: String
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("What's new in Keyrate \(version)").font(.system(.title2, weight: .bold))
            item("chart.line.uptrend.xyaxis", "A new Progress tab", "Your bests and your trend.")
            item("scope", "Keyrate Pro", "Drill the keys you miss most, and see them all on a heat map. 3 days free.")
            item("gearshape", "A native look", "The system's own tab bar, toolbar and settings.")
            Button { dismiss() } label: { Text("Continue").frame(maxWidth: .infinity) }
                .buttonStyle(.borderedProminent).controlSize(.large).keyboardShortcut(.defaultAction)
        }
        .padding(28).frame(maxWidth: 420)
    }
    private func item(_ icon: String, _ title: String, _ body: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon).font(.title3).frame(width: 28)
            VStack(alignment: .leading, spacing: 2) { Text(title).fontWeight(.semibold); Text(body).foregroundStyle(.secondary) }
        }
    }
}
