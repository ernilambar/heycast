import AppKit
import SwiftUI

/// The five panes of the single main window. The menu bar selects a tab
/// instead of opening a separate window.
enum MainTab: String, CaseIterable, Identifiable {
    case general
    case shortcuts
    case snippets
    case permissions
    case about

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: "General"
        case .shortcuts: "Shortcuts"
        case .snippets: "Snippets"
        case .permissions: "Permissions"
        case .about: "About"
        }
    }

    var symbol: String {
        switch self {
        case .general: "gearshape"
        case .shortcuts: "keyboard"
        case .snippets: "doc.text"
        case .permissions: "hand.raised"
        case .about: "info.circle"
        }
    }
}

/// State shared by the window and every pane. One instance lives for the
/// app's lifetime, so switching tabs keeps the recorder, scroll position and
/// loaded values.
@MainActor
final class MainViewModel: ObservableObject {
    @Published var tab: MainTab = .general
    let settings: SettingsModel
    let permissions = PermissionsModel()
    let about: AboutInfo
    let icon: NSImage

    init(
        configURL: URL = SupportDirectory.configFile,
        snippetsDirectory: @escaping () -> URL,
        registrationIssues: @escaping () -> [KeymapAction: String],
        onApply: @escaping () -> Void
    ) {
        settings = SettingsModel(
            configURL: configURL,
            snippetsDirectory: snippetsDirectory,
            registrationIssues: registrationIssues,
            onApply: onApply
        )
        about = AboutInfo.current()
        icon = NSApp.applicationIconImage ?? StatusBarIcon.image
    }
}

/// Owns the single main window. Settings, Permissions and About select a tab
/// on this window instead of opening their own; the window is never rebuilt,
/// so reopening keeps its position, recorder and scroll state.
@MainActor
final class MainWindowController: NSObject, NSWindowDelegate {
    private let model: MainViewModel
    private var window: NSWindow?

    init(
        configURL: URL = SupportDirectory.configFile,
        snippetsDirectory: @escaping () -> URL,
        registrationIssues: @escaping () -> [KeymapAction: String],
        onApply: @escaping () -> Void
    ) {
        model = MainViewModel(
            configURL: configURL,
            snippetsDirectory: snippetsDirectory,
            registrationIssues: registrationIssues,
            onApply: onApply
        )
        super.init()
    }

    func show(_ tab: MainTab) {
        model.tab = tab
        let window = self.window ?? makeWindow()
        refreshSettings()
        refreshPermissions()
        window.makeKeyAndOrderFront(nil)
        // `activate()` alone is ignored when a background launch (open, a
        // build script) has no user intent behind it.
        NSApp.activate(ignoringOtherApps: true)
    }

    var isVisible: Bool { window?.isVisible ?? false }

    /// Re-reads `config.json` after an external edit or a hotkey re-register.
    func refreshSettings() {
        model.settings.reload()
    }

    /// Re-reads TCC state after returning from System Settings.
    func refreshPermissions() {
        model.permissions.refresh()
    }

    /// Seeds and opens `config.json` for keys without a UI. The palette
    /// command uses this too, so both entry points share one implementation.
    func editConfig() {
        model.settings.editConfig()
    }

    private func makeWindow() -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 640, height: 620),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        window.title = "Heycast"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.backgroundColor = .windowBackgroundColor
        window.contentViewController = NSHostingController(rootView: MainView(model: model))
        // Assigning a hosting controller resizes the window to the root view's
        // fitting size; restore the fixed content size the plan specifies.
        window.setContentSize(NSSize(width: 640, height: 620))
        window.delegate = self
        window.center()

        self.window = window
        return window
    }

    func windowWillClose(_ notification: Notification) {
        model.settings.cancelRecording()
    }
}
