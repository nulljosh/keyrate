import SwiftUI
#if os(macOS)
import AppKit
#endif

/// The app's frame is the system's own: a tab bar on iPhone and iPad, the window toolbar on the Mac (where settings
/// live in the Settings window, Cmd-,). The system gives both their glass on iOS and macOS 26.
struct RootView: View {
    @ObservedObject private var pro = ProStore.shared
    enum Tab: String { case test, progress, settings }
    /// `open Keyrate.app --args -openTab settings` (or progress) starts on that tab, for QA screenshots.
    @State private var tab = Tab(rawValue: UserDefaults.standard.string(forKey: "openTab") ?? "") ?? .test

    /// The splash plays once, on the very first launch, over the bars too. Store shots skip it.
    @State private var splash = UserDefaults.standard.string(forKey: "seenVersion") == nil && UserDefaults.standard.string(forKey: "shot") == nil

    var body: some View {
        screens.proPlans($pro.showingPlans)
            .overlay { if splash { Splash(shown: $splash, bg: Palette.system.bg) } }
    }

    #if os(macOS)
    private var screens: some View {
        Group {
            switch tab {
            case .test: ContentView()
            case .progress: ProgressScreen()
            case .settings: SettingsScreen() // only for -openTab settings; people use the Settings window
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { // Cmd-Option-1 and 2, as before
            Group {
                Button("Test") { tab = .test }.keyboardShortcut("1", modifiers: [.command, .option])
                Button("Progress") { tab = .progress }.keyboardShortcut("2", modifiers: [.command, .option])
            }
            .opacity(0).frame(width: 0, height: 0).accessibilityHidden(true)
        }
        .toolbar {
            ToolbarItem(placement: .navigation) {
                Picker("View", selection: $tab) {
                    Image(systemName: "keyboard").accessibilityLabel("Test").tag(Tab.test)
                    Image(systemName: "chart.line.uptrend.xyaxis").accessibilityLabel("Progress").tag(Tab.progress)
                }
                .pickerStyle(.segmented)
                .help("Test or progress")
            }
            ToolbarItem(placement: .automatic) { settingsButton }
        }
        .frame(minWidth: 720, minHeight: 560)
    }

    @ViewBuilder private var settingsButton: some View {
        if #available(macOS 14, *) {
            SettingsLink { Label("Settings", systemImage: "gearshape") }.help("Settings")
        } else {
            Button { NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil) } label: { Label("Settings", systemImage: "gearshape") }
                .help("Settings")
        }
    }
    #else
    private var screens: some View {
        TabView(selection: $tab) {
            NavigationStack { ContentView() }
                .tabItem { Label("Test", systemImage: "keyboard") }.tag(Tab.test)
            NavigationStack { ProgressScreen() }
                .tabItem { Label("Progress", systemImage: "chart.line.uptrend.xyaxis") }.tag(Tab.progress)
            NavigationStack { SettingsScreen() }
                .tabItem { Label("Settings", systemImage: "gearshape") }.tag(Tab.settings)
        }
    }
    #endif
}
