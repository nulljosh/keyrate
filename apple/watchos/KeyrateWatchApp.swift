import SwiftUI

@main
struct KeyrateWatchApp: App {
    var body: some Scene {
        WindowGroup {
            GlanceView(title: "Keyrate", empty: "Finish a test on your iPhone and your speeds show up here.", tint: .orange)
        }
    }
}
