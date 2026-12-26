import Foundation

/// A System Settings pane that the palette can open.
struct SettingsPane: Identifiable, Hashable, Sendable {
    let bundleIdentifier: String
    let name: String
    /// The `.appex` bundle, used for the row icon.
    let url: URL

    var id: String { bundleIdentifier }
}

/// Builds the list of System Settings panes from the ExtensionKit bundles.
enum SettingsCatalog {
    static let batteryBundleIdentifier = "com.apple.Battery-Settings.extension"

    private static let extensionsDirectory = URL(
        fileURLWithPath: "/System/Library/ExtensionKit/Extensions",
        isDirectory: true
    )
    private static let extensionPointIdentifier = "com.apple.Settings.extension.ui"

    /// Panes that are niche, need specific hardware or accounts, or did not
    /// navigate through `x-apple.systempreferences:` when tested on macOS
    /// 27.2.1. The URL scheme can accept a pane and still leave the previous
    /// pane showing, so those four (Background Security Improvements, Family,
    /// Game Controllers and Mouse) are excluded explicitly.
    private static let excludedBundleIdentifiers: Set<String> = [
        "com.apple.CD-DVD-Settings.extension",
        "com.apple.ClassKit-Settings.extension",
        "com.apple.Classroom-Settings.extension",
        "com.apple.FollowUpSettings.FollowUpSettingsExtension",
        "com.apple.HeadphoneSettings",
        "com.apple.SecurityImprovements-Settings.extension",
        "com.apple.Family-Settings.extension",
        "com.apple.Game-Controller-Settings.extension",
        "com.apple.Mouse-Settings.extension"
    ]

    /// The only pane whose raw name is not user-facing.
    private static let nameOverrides = [
        batteryBundleIdentifier: "Battery"
    ]

    /// Scans off the main actor because every bundle reads its Info.plist.
    static func load() async -> [SettingsPane] {
        await Task.detached(priority: .userInitiated) {
            scan()
        }.value
    }

    private static func scan() -> [SettingsPane] {
        let fileManager = FileManager.default
        guard let entries = try? fileManager.contentsOfDirectory(
            at: extensionsDirectory,
            includingPropertiesForKeys: nil,
            options: []
        ) else { return [] }

        let panes = entries.compactMap { url -> SettingsPane? in
            guard url.pathExtension.caseInsensitiveCompare("appex") == .orderedSame,
                  let bundle = Bundle(url: url),
                  let info = bundle.infoDictionary else { return nil }
            return makePane(
                url: url,
                info: info,
                localizedInfo: bundle.localizedInfoDictionary
            )
        }

        return panes.sorted {
            let comparison = $0.name.localizedStandardCompare($1.name)
            if comparison == .orderedSame {
                return $0.bundleIdentifier < $1.bundleIdentifier
            }
            return comparison == .orderedAscending
        }
    }

    /// Filters one bundle and resolves its display name. Kept pure so tests do
    /// not depend on the panes installed on the current macOS.
    static func makePane(
        url: URL,
        info: [String: Any],
        localizedInfo: [String: Any]?
    ) -> SettingsPane? {
        guard let bundleIdentifier = info["CFBundleIdentifier"] as? String,
              !bundleIdentifier.isEmpty,
              !excludedBundleIdentifiers.contains(bundleIdentifier),
              let attributes = info["EXAppExtensionAttributes"] as? [String: Any],
              attributes["EXExtensionPointIdentifier"] as? String == extensionPointIdentifier,
              let settingsAttributes = attributes["SettingsExtensionAttributes"] as? [String: Any],
              settingsAttributes["allowsXAppleSystemPreferencesURLScheme"] as? Bool == true
        else { return nil }

        return SettingsPane(
            bundleIdentifier: bundleIdentifier,
            name: displayName(
                bundleIdentifier: bundleIdentifier,
                localizedInfo: localizedInfo,
                info: info
            ),
            url: url
        )
    }

    static func displayName(
        bundleIdentifier: String,
        localizedInfo: [String: Any]?,
        info: [String: Any]
    ) -> String {
        if let override = nameOverrides[bundleIdentifier] {
            return override
        }

        let names = [
            localizedInfo?["CFBundleDisplayName"] as? String,
            info["CFBundleDisplayName"] as? String,
            info["CFBundleName"] as? String
        ]
        return names.compactMap { $0 }.first(where: { !$0.isEmpty }) ?? bundleIdentifier
    }
}
