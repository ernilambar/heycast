import AppKit
import SwiftUI

/// The single window's tab bar. Panes are filled in by the settings,
/// permissions and about refactors; the tab selection and window chrome stay
/// stable across them.
struct MainView: View {
    @ObservedObject var model: MainViewModel

    var body: some View {
        TabView(selection: $model.tab) {
            ForEach(MainTab.allCases) { tab in
                placeholder(tab)
                    .tabItem {
                        Label(tab.title, systemImage: tab.symbol)
                    }
                    .tag(tab)
            }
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
