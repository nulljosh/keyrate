import SwiftUI

/// The Mac Settings window (Cmd-,): the same screen as the Settings tab, account first and appearance below.
struct SettingsView: View {
    @AppStorage("appearance") private var appearance = Appearance.system
    var body: some View {
        SettingsScreen().frame(width: 480, height: 600).preferredColorScheme(appearance.scheme)
    }
}
