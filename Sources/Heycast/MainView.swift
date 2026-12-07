import AppKit
import SwiftUI

/// The single window's tab bar. Settings panes are live; the permission and
/// about panes are filled in by their refactors.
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

            placeholder(.about)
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

    private func placeholder(_ tab: MainTab) -> some View {
        Text(tab.title)
            .font(.system(size: 20, weight: .semibold))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
