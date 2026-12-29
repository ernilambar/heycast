import AppKit
import Darwin
import Dispatch

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let palette = PaletteController()
    private let windowManager = WindowManager()
    private var main: MainWindowController?
    private var hotKeyControllers: [KeymapAction: HotKeyController] = [:]
    private var keymap: Keymap?
    private var snippetsDirectory: URL?
    private var snippetExpander: SnippetExpander?
    private var statusItem: NSStatusItem?
    private var configWatcher: DispatchSourceFileSystemObject?
    private var pendingConfigApply: DispatchWorkItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        configureMainWindow()
        installStatusItem()

        palette.onAccessibilityMissing = { [weak self] in self?.main?.show(.permissions) }
        palette.onCommand = { [weak self] command in self?.performCommand(command) }
        // The folder watcher misses in-place edits to a snippet file.
        palette.onOpen = { [weak self] in self?.snippetExpander?.reload() }
        windowManager.onAccessibilityMissing = { [weak self] in self?.main?.show(.permissions) }

        // Resolve config, register hot keys and start the snippet expander.
        // Accessibility is only needed for snippets and window commands, so
        // the permissions tab is offered at first use.
        applyConfig()
        startConfigWatcher()
    }

    /// The Permissions tab sends the user to System Settings; retry the tap
    /// when they return so a new Accessibility grant takes effect without a
    /// relaunch.
    func applicationDidBecomeActive(_ notification: Notification) {
        snippetExpander?.startIfNeeded()
        // Returning from System Settings → Login Items or Accessibility must
        // show the new state, not the one from before the user left.
        main?.refreshSettings()
        main?.refreshPermissions()
    }

    /// Launching the app again opens Settings: the way back when the menu-bar
    /// icon is hidden and the palette shortcut is disabled or taken.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        main?.show(.general)
        return false
    }

    private func configureMainWindow() {
        let snippetsDirectory: () -> URL = { [weak self] in
            self?.snippetsDirectory ?? SupportDirectory.defaultSnippets
        }
        let registrationIssues: () -> [KeymapAction: String] = { [weak self] in
            self?.registrationIssues() ?? [:]
        }
        let onApply: () -> Void = { [weak self] in
            self?.applyConfig()
        }

        main = MainWindowController(
            snippetsDirectory: snippetsDirectory,
            registrationIssues: registrationIssues,
            onApply: onApply
        )
    }

    // MARK: - Config

    /// Applies `config.json` in place: hot keys are re-registered and the
    /// snippets folder is re-resolved, so a settings change or a hand edit
    /// needs no relaunch. Unchanged values are left alone to avoid churn.
    private func applyConfig() {
        let config: AppConfig
        switch AppConfig.loadResult() {
        case .success(let loaded):
            config = loaded
        case .failure:
            // A typo in a hand edit must not re-register the defaults over
            // the user's shortcuts; keep what is running until it is fixed.
            guard keymap == nil else {
                main?.refreshSettings()
                return
            }
            config = AppConfig()
        }
        statusItem?.isVisible = config.showMenuBarIcon ?? true

        let keymap = config.resolvedKeymap()
        if keymap != self.keymap {
            installKeymap(keymap)
        }

        let directory = config.snippetsDirectoryURL()
        if directory != snippetsDirectory {
            snippetsDirectory = directory
            logSnippetsDirectory(directory)
            snippetExpander?.setDirectory(directory)
            palette.setSnippetsDirectory(directory)
        }
        if snippetExpander == nil {
            snippetExpander = makeSnippetExpander(directory: directory)
        }
        snippetExpander?.startIfNeeded()

        main?.refreshSettings()
    }

    /// Watches the support folder rather than the file: an atomic save replaces
    /// the file, so a file descriptor on it would stop seeing writes.
    private func startConfigWatcher() {
        let directory = SupportDirectory.url
        do {
            try FileManager.default.createDirectory(
                at: directory,
                withIntermediateDirectories: true
            )
        } catch {
            NSLog(
                "Heycast: cannot create %@: %@",
                directory.path,
                error.localizedDescription
            )
            return
        }

        let descriptor = open(directory.path, O_EVTONLY)
        guard descriptor >= 0 else {
            NSLog("Heycast: cannot watch %@ for config changes", directory.path)
            return
        }

        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: descriptor,
            eventMask: [.write, .extend, .rename, .delete],
            queue: .main
        )
        source.setEventHandler { [weak self] in
            MainActor.assumeIsolated {
                self?.scheduleConfigApply()
            }
        }
        source.setCancelHandler {
            close(descriptor)
        }
        source.resume()
        configWatcher = source
    }

    /// One save can produce several filesystem events; reload once they settle.
    private func scheduleConfigApply() {
        pendingConfigApply?.cancel()
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated {
                self?.applyConfig()
            }
        }
        pendingConfigApply = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15, execute: work)
    }

    private func makeSnippetExpander(directory: URL) -> SnippetExpander {
        SnippetExpander(directory: directory) { [weak self] in
            guard let self else { return false }
            return !self.palette.isVisible && !(self.main?.isVisible ?? false)
        }
    }

    @discardableResult
    private func logSnippetsDirectory(_ directory: URL) -> URL {
        let scan = SnippetLibrary.scan(from: directory)
        NSLog(
            "Heycast: snippets directory: %@ (%d snippets, %d invalid)",
            directory.path,
            scan.snippets.count,
            scan.invalid.count
        )
        return directory
    }

    private func installKeymap(_ keymap: Keymap) {
        for controller in hotKeyControllers.values {
            controller.unregister()
        }
        hotKeyControllers.removeAll()
        self.keymap = keymap

        for action in KeymapAction.allCases {
            guard let hotKey = keymap[action] else {
                if action.defaultShortcut != nil {
                    NSLog("Heycast: keymap %@: disabled", action.rawValue)
                }
                continue
            }

            NSLog("Heycast: keymap %@: %@", action.rawValue, hotKey.displayString)
            let controller = HotKeyController(hotKey: hotKey) { [weak self] in
                self?.perform(action, toggling: true)
            }
            if let message = controller.status.message {
                NSLog("Heycast: keymap %@: %@", action.rawValue, message)
            }
            hotKeyControllers[action] = controller
        }
    }

    /// Registration failures, surfaced in the main window instead of only in
    /// the log.
    private func registrationIssues() -> [KeymapAction: String] {
        var issues: [KeymapAction: String] = [:]
        for (action, controller) in hotKeyControllers {
            if let message = controller.status.message {
                issues[action] = message
            }
        }
        return issues
    }

    private func perform(_ action: KeymapAction, toggling: Bool) {
        switch action {
        case .palette:
            if toggling {
                palette.toggle(scope: .all)
            } else {
                palette.show(scope: .all)
            }
        case .snippets:
            if toggling {
                palette.toggle(scope: .snippets)
            } else {
                palette.show(scope: .snippets)
            }
        case .window(let action):
            performWindow(action)
        }
    }

    /// Window commands apply to the app that was in front before Heycast took
    /// focus, so opening the palette first does not change the target.
    private func performWindow(_ action: WindowAction) {
        let target = targetApplicationForWindows()
        if palette.isVisible {
            palette.hide()
        }

        guard let target, !target.isTerminated,
              target.processIdentifier != ProcessInfo.processInfo.processIdentifier
        else {
            NSLog("Heycast: window %@: no app in front", action.rawValue)
            Toast.show("No window to move.")
            return
        }

        windowManager.perform(action, on: target)
        target.activate(from: .current)
    }

    private func targetApplicationForWindows() -> NSRunningApplication? {
        let frontmost = NSWorkspace.shared.frontmostApplication
        if frontmost == nil || frontmost?.bundleIdentifier == Bundle.main.bundleIdentifier {
            // With Settings in front, the palette's target is from an
            // earlier open and no longer what the user is looking at.
            if !palette.isVisible, main?.isVisible ?? false { return nil }
            return palette.previousApplication
        }
        return frontmost
    }

    // MARK: - Commands

    private func performCommand(_ command: PaletteCommand) {
        switch command {
        case .sleep:
            // pmset asks the system to sleep; it needs no Accessibility or
            // Automation grant and opens no prompt.
            run("/usr/bin/pmset", arguments: ["sleepnow"])
        case .openPermissions:
            main?.show(.permissions)
        case .openConfig:
            main?.editConfig()
        case .openSettings:
            main?.show(.general)
        case .quit:
            NSApp.terminate(nil)
        }
    }

    /// Runs a short helper off the main thread and logs a non-zero exit, so a
    /// failed command is visible in Console instead of doing nothing quietly.
    private func run(_ tool: String, arguments: [String]) {
        Task.detached(priority: .userInitiated) {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: tool)
            process.arguments = arguments

            do {
                try process.run()
                process.waitUntilExit()
                if process.terminationStatus != 0 {
                    NSLog(
                        "Heycast: %@ %@ exited with %d",
                        tool,
                        arguments.joined(separator: " "),
                        process.terminationStatus
                    )
                }
            } catch {
                NSLog(
                    "Heycast: cannot run %@: %@",
                    tool,
                    error.localizedDescription
                )
            }
        }
    }

    // MARK: - Menu

    private func installStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = StatusBarIcon.image
        item.button?.target = self
        item.button?.action = #selector(statusItemClicked)
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        statusItem = item
    }

    @objc private func statusItemClicked() {
        showMenu()
    }

    private func showMenu() {
        let menu = NSMenu()

        for action in KeymapAction.allCases {
            guard let title = action.menuTitle else { continue }
            let hotKey = keymap?[action]
            let item = menu.addItem(
                withTitle: title,
                action: #selector(menuActionSelected(_:)),
                keyEquivalent: hotKey?.keyEquivalent ?? ""
            )
            item.keyEquivalentModifierMask = hotKey?.menuModifiers ?? []
            item.representedObject = action.rawValue
            item.target = self
        }

        addWindowMenu(to: menu)
        menu.addItem(.separator())

        menu.addItem(
            withTitle: "Settings…",
            action: #selector(openSettings),
            keyEquivalent: ","
        ).target = self

        menu.addItem(
            withTitle: "Permissions…",
            action: #selector(openPermissions),
            keyEquivalent: ""
        ).target = self
        menu.addItem(.separator())
        menu.addItem(
            withTitle: "About Heycast",
            action: #selector(openAbout),
            keyEquivalent: ""
        ).target = self
        menu.addItem(.separator())
        menu.addItem(
            withTitle: "Quit Heycast",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
        statusItem?.menu = menu
        statusItem?.button?.performClick(nil)
        // Detach again so the next click opens a fresh menu.
        statusItem?.menu = nil
    }

    /// Window commands get a submenu so the top level stays short. Actions
    /// without a hotkey remain clickable.
    private func addWindowMenu(to menu: NSMenu) {
        let windowMenu = NSMenu(title: "Window")

        for action in KeymapAction.allCases {
            guard case .window(let windowAction) = action else { continue }

            // Undo is a distinct action, not another layout: separate it so it
            // cannot be mistaken for a sixth placement.
            if windowAction == .undo {
                windowMenu.addItem(.separator())
            }

            let hotKey = keymap?[action]
            let item = windowMenu.addItem(
                withTitle: windowAction.title,
                action: #selector(menuActionSelected(_:)),
                keyEquivalent: hotKey?.keyEquivalent ?? ""
            )
            item.keyEquivalentModifierMask = hotKey?.menuModifiers ?? []
            item.representedObject = action.rawValue
            item.target = self
        }

        let item = menu.addItem(withTitle: "Window", action: nil, keyEquivalent: "")
        item.submenu = windowMenu
    }

    @objc private func menuActionSelected(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let action = KeymapAction(rawValue: raw)
        else { return }
        perform(action, toggling: false)
    }

    @objc private func openSettings() {
        main?.show(.general)
    }

    @objc private func openPermissions() {
        main?.show(.permissions)
    }

    @objc private func openAbout() {
        main?.show(.about)
    }
}
