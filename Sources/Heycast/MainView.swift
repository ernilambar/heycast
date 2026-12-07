import AppKit
import SwiftUI

/// The single window's tab bar. Each tab hosts its pane; the window itself
/// stays fixed and is never rebuilt.
struct MainView: View {
    @ObservedObject var model: MainViewModel

    var body: some View {
        TabView(selection: $model.tab) {
            SettingsPane(model: model.settings) {
                GeneralSettingsPane(model: model.settings)
            }
            .tabItem {
                Label(MainTab.general.title, systemImage: MainTab.general.symbol)
            }
            .tag(MainTab.general)

            SettingsPane(model: model.settings) {
                ShortcutsSettingsPane(model: model.settings)
            }
            .tabItem {
                Label(MainTab.shortcuts.title, systemImage: MainTab.shortcuts.symbol)
            }
            .tag(MainTab.shortcuts)

            SettingsPane(model: model.settings) {
                SnippetsSettingsPane(model: model.settings)
            }
            .tabItem {
                Label(MainTab.snippets.title, systemImage: MainTab.snippets.symbol)
            }
            .tag(MainTab.snippets)

            PermissionsView(model: model.permissions)
                .tabItem {
                    Label(MainTab.permissions.title, systemImage: MainTab.permissions.symbol)
                }
                .tag(MainTab.permissions)

            AboutView(info: model.about, icon: model.icon)
                .tabItem {
                    Label(MainTab.about.title, systemImage: MainTab.about.symbol)
                }
                .tag(MainTab.about)
        }
        // fullSizeContentView puts the traffic lights over the top-leading
        // corner, so the tab bar starts below them.
        .padding(.top, 28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}
