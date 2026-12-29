import AppKit
import Carbon.HIToolbox
import Combine

/// Backs the settings tabs. `config.json` stays the source of truth: every
/// change is written atomically and applied immediately, and the rows are
/// rebuilt from the file the same way the app resolves it at launch.
@MainActor
final class SettingsModel: ObservableObject {
    @Published private(set) var shortcuts: [KeymapAction: HotKey?] = [:]
    @Published private(set) var snippetsPath = ""
    /// Whether `config.json` leaves the snippets folder at its default. A
    /// custom path is written only while this is false, so resetting drops the
    /// key instead of pinning today's default path.
    @Published private(set) var isUsingDefaultSnippetsDirectory = true
    @Published private(set) var showsMenuBarIcon = true
    @Published private(set) var launchAtLogin: LoginItem.State = .disabled
    @Published private(set) var recording: KeymapAction?
    @Published private(set) var issues: [KeymapAction: String] = [:]
    @Published private(set) var errorMessage: String?
    /// A problem in `config.json` that is not a failed write, such as an
    /// action name no release knows.
    @Published private(set) var configWarning: String?

    private let configURL: URL
    private let snippetsDirectory: () -> URL
    private let registrationIssues: () -> [KeymapAction: String]
    /// Live macOS reservations by default; tests pin them so results do not
    /// depend on the machine's System Settings.
    private let systemReservations: () -> [HotKey: SystemShortcut]
    private let onApply: () -> Void
    private var monitor: Any?
    private var configIssues: [KeymapAction: String] = [:]

    init(
        configURL: URL = SupportDirectory.configFile,
        snippetsDirectory: @escaping () -> URL,
        registrationIssues: @escaping () -> [KeymapAction: String],
        systemReservations: @escaping () -> [HotKey: SystemShortcut] = { SystemShortcuts.reservations() },
        onApply: @escaping () -> Void
    ) {
        self.configURL = configURL
        self.snippetsDirectory = snippetsDirectory
        self.registrationIssues = registrationIssues
        self.systemReservations = systemReservations
        self.onApply = onApply
    }

    var hasIssues: Bool { !issues.isEmpty }

    func shortcut(for action: KeymapAction) -> HotKey? {
        shortcuts[action] ?? nil
    }

    // MARK: - Config file

    /// Seeds `config.json` on first use and hands it to the default editor.
    /// The window owns this action; the palette command routes here too.
    func editConfig() {
        do {
            let url = try AppConfig.prepareForEditing(at: configURL)
            if !NSWorkspace.shared.open(url) {
                NSWorkspace.shared.activateFileViewerSelecting([url])
            }
        } catch {
            NSLog(
                "Heycast: cannot prepare config at %@: %@",
                configURL.path,
                error.localizedDescription
            )
            errorMessage = "Could not open config.json: \(error.localizedDescription)"
            NSWorkspace.shared.activateFileViewerSelecting([configURL.deletingLastPathComponent()])
        }
    }

    func revealConfigFile() {
        _ = try? AppConfig.prepareForEditing(at: configURL)
        NSWorkspace.shared.activateFileViewerSelecting([configURL])
    }

    /// Reads the file back, so an external edit and the settings window
    /// cannot drift apart.
    func reload() {
        let config: AppConfig
        switch AppConfig.loadResult(from: configURL) {
        case .success(let loaded):
            config = loaded
            errorMessage = nil
        case .failure:
            config = AppConfig()
            errorMessage = "config.json is invalid; fix it before changing settings."
        }
        let keymap = config.resolvedKeymap()
        var shortcuts: [KeymapAction: HotKey?] = [:]
        for action in KeymapAction.allCases {
            shortcuts[action] = keymap[action]
        }
        self.shortcuts = shortcuts
        snippetsPath = Self.displayPath(snippetsDirectory())
        let configured = config.snippetsDirectory?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        isUsingDefaultSnippetsDirectory = configured?.isEmpty ?? true
        showsMenuBarIcon = config.showMenuBarIcon ?? true
        launchAtLogin = LoginItem.state
        configIssues = config.keymapIssues()
        let unknown = config.unknownKeymapActions
        configWarning = unknown.isEmpty
            ? nil
            : "config.json names unknown actions: \(unknown.joined(separator: ", "))."
        refreshIssues()
    }

    // MARK: - Shortcuts

    func beginRecording(_ action: KeymapAction) {
        cancelRecording()
        recording = action
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            let consumed = MainActor.assumeIsolated { self.handleRecording(event) }
            return consumed ? nil : event
        }
    }

    func cancelRecording() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
        }
        monitor = nil
        recording = nil
    }

    func setShortcut(_ hotKey: HotKey?, for action: KeymapAction) {
        guard shortcut(for: action) != hotKey else { return }
        shortcuts[action] = hotKey
        save()
    }

    // MARK: - Snippets

    func chooseSnippetsDirectory() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.directoryURL = snippetsDirectory()
        panel.prompt = "Choose"
        panel.message = "Choose the folder Heycast reads snippets from."

        guard panel.runModal() == .OK, let url = panel.url else { return }
        snippetsPath = Self.displayPath(url)
        isUsingDefaultSnippetsDirectory = false
        save()
    }

    /// Clears the `snippetsDirectory` override so the default folder applies
    /// again. The folder is not deleted: it is created on demand, and an empty
    /// folder is how the user has no snippets.
    func useDefaultSnippetsDirectory() {
        guard !isUsingDefaultSnippetsDirectory else { return }
        isUsingDefaultSnippetsDirectory = true
        snippetsPath = Self.displayPath(SupportDirectory.defaultSnippets)
        save()
    }

    func revealSnippetsDirectory() {
        NSWorkspace.shared.activateFileViewerSelecting([snippetsDirectory()])
    }

    // MARK: - Menu-bar icon

    func setShowsMenuBarIcon(_ shown: Bool) {
        guard showsMenuBarIcon != shown else { return }
        showsMenuBarIcon = shown
        save()
    }

    // MARK: - Login item

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            launchAtLogin = try LoginItem.setEnabled(enabled)
            errorMessage = nil
            if launchAtLogin == .requiresApproval {
                LoginItem.openSettings()
            }
        } catch {
            NSLog(
                "Heycast: cannot change Launch at Login: %@",
                error.localizedDescription
            )
            errorMessage = "Could not change Launch at Login: \(error.localizedDescription)"
            launchAtLogin = LoginItem.state
        }
    }

    // MARK: - Saving

    /// Writes only what differs from the shipped defaults, plus an explicit
    /// `""` for disabled actions. Leaving a default unset means a future
    /// release can change that default; writing every action would pin it.
    private func save() {
        let current = AppConfig.load(from: configURL).keymaps ?? [:]
        var keymaps: [String: String] = [:]

        for action in KeymapAction.allCases {
            guard let hotKey = shortcut(for: action) else {
                if action.defaultShortcut != nil || current[action.rawValue] != nil {
                    keymaps[action.rawValue] = ""
                }
                continue
            }

            if hotKey != action.defaultShortcut {
                keymaps[action.rawValue] = hotKey.configString
            }
        }

        do {
            try AppConfig.save(
                keymaps: keymaps,
                snippetsDirectory: isUsingDefaultSnippetsDirectory ? nil : snippetsPath,
                showMenuBarIcon: showsMenuBarIcon,
                at: configURL
            )
            errorMessage = nil
            configIssues = AppConfig.load(from: configURL).keymapIssues()
            onApply()
            refreshIssues()
        } catch {
            NSLog(
                "Heycast: cannot save config at %@: %@",
                configURL.path,
                error.localizedDescription
            )
            errorMessage = "Could not save config.json: \(error.localizedDescription)"
        }
    }

    /// Config, registration and macOS problems can all hit one row; they are
    /// joined so none hides another.
    private func refreshIssues() {
        var issues = configIssues
        func add(_ message: String, for action: KeymapAction) {
            issues[action] = issues[action].map { "\($0) \(message)" } ?? message
        }
        for (action, message) in registrationIssues() {
            add(message, for: action)
        }
        let reserved = systemReservations()
        for action in KeymapAction.allCases {
            guard let hotKey = shortcut(for: action),
                  let owner = reserved[hotKey]
            else { continue }
            add("\(owner.title) already uses \(hotKey.displayString).", for: action)
        }
        self.issues = issues
    }

    // MARK: - Recording

    /// Returns whether the key was consumed, so the caller can keep or swallow
    /// the event without passing `NSEvent` across an isolation boundary.
    private func handleRecording(_ event: NSEvent) -> Bool {
        guard let action = recording else { return false }

        switch Int(event.keyCode) {
        case kVK_Escape:
            cancelRecording()
            return true
        case kVK_Delete:
            setShortcut(nil, for: action)
            cancelRecording()
            return true
        default:
            break
        }

        guard let hotKey = HotKey.from(
            keyCode: UInt32(event.keyCode),
            modifiers: Self.carbonModifiers(from: event.modifierFlags)
        ) else {
            // A bare key or shift-only combination cannot be global.
            NSSound.beep()
            return true
        }

        record(hotKey, for: action)
        cancelRecording()
        return true
    }

    /// Saves a recorded shortcut unless another action already owns it:
    /// the config would keep only one of the two, silently.
    func record(_ hotKey: HotKey, for action: KeymapAction) {
        if let owner = KeymapAction.allCases.first(where: { $0 != action && shortcut(for: $0) == hotKey }) {
            NSSound.beep()
            issues[action] = "\(hotKey.displayString) is already used by \(owner.settingsTitle)."
            return
        }
        setShortcut(hotKey, for: action)
    }

    private static func carbonModifiers(from flags: NSEvent.ModifierFlags) -> UInt32 {
        var modifiers: UInt32 = 0
        if flags.contains(.control) { modifiers |= UInt32(controlKey) }
        if flags.contains(.option) { modifiers |= UInt32(optionKey) }
        if flags.contains(.shift) { modifiers |= UInt32(shiftKey) }
        if flags.contains(.command) { modifiers |= UInt32(cmdKey) }
        return modifiers
    }

    /// `~/Documents/snippets` instead of an absolute path, matching what
    /// `config.json` accepts.
    /// Only a whole path component counts: `/Users/ann2` is not under
    /// `/Users/ann`, and `~2` would name another user's home.
    static func displayPath(
        _ url: URL,
        home: String = FileManager.default.homeDirectoryForCurrentUser.path
    ) -> String {
        let path = url.standardizedFileURL.path
        guard path == home || path.hasPrefix(home + "/") else { return path }
        return "~" + path.dropFirst(home.count)
    }
}
