import AppKit
import SwiftUI

/// Backs the Permissions tab: the current TCC answer for each permission and
/// the in-flight consent request.
///
/// The tab never opens by itself at launch: Accessibility is only needed for
/// snippets and window commands, so the app deep-links here the first time one
/// of those is blocked, and always from the menu.
@MainActor
final class PermissionsModel: ObservableObject {
    let permissions = Permission.allCases

    @Published private(set) var statuses: [Permission: PermissionStatus] = [:]
    @Published private(set) var pending: Permission?

    func status(for permission: Permission) -> PermissionStatus {
        statuses[permission] ?? .notDetermined
    }

    /// macOS keys a grant to the bundle path, so a copy running from a build
    /// folder or a Downloads unzip gets a grant that a later move loses.
    nonisolated static func needsMoveToApplications(for bundleURL: URL = Bundle.main.bundleURL) -> Bool {
        let path = bundleURL.standardizedFileURL.path
        return path != "/Applications" && !path.hasPrefix("/Applications/")
    }

    // MARK: - Actions

    func refresh() {
        var updated: [Permission: PermissionStatus] = [:]
        for permission in permissions {
            updated[permission] = permission.status()
        }
        statuses = updated
    }

    func grant(_ permission: Permission) {
        guard pending == nil else { return }
        guard permission.canPrompt, status(for: permission) == .notDetermined else {
            permission.openSettings()
            return
        }

        pending = permission
        Task {
            await permission.request()
            pending = nil
            refresh()
        }
    }
}
