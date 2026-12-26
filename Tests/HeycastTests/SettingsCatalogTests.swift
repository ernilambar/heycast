import Foundation
import Testing

@testable import Heycast

private let settingsURL = URL(fileURLWithPath: "/System/Library/ExtensionKit/Extensions/Pane.appex")

private func info(
    bundleIdentifier: String = "com.example.Pane",
    displayName: String? = "Raw Display",
    bundleName: String? = "Bundle Name",
    extensionPoint: String? = "com.apple.Settings.extension.ui",
    allowsURLScheme: Bool? = true
) -> [String: Any] {
    var settingsAttributes: [String: Any] = [:]
    if let allowsURLScheme {
        settingsAttributes["allowsXAppleSystemPreferencesURLScheme"] = allowsURLScheme
    }
    var attributes: [String: Any] = [
        "SettingsExtensionAttributes": settingsAttributes
    ]
    if let extensionPoint {
        attributes["EXExtensionPointIdentifier"] = extensionPoint
    }

    var result: [String: Any] = [
        "CFBundleIdentifier": bundleIdentifier,
        "EXAppExtensionAttributes": attributes
    ]
    if let displayName {
        result["CFBundleDisplayName"] = displayName
    }
    if let bundleName {
        result["CFBundleName"] = bundleName
    }
    return result
}

@Suite struct SettingsCatalogTests {
    @Test func filterKeepsOnlySettingsPanesThatUseTheURLScheme() {
        #expect(
            SettingsCatalog.makePane(url: settingsURL, info: info(), localizedInfo: nil) != nil
        )
        #expect(
            SettingsCatalog.makePane(
                url: settingsURL,
                info: info(extensionPoint: "com.apple.other.extension"),
                localizedInfo: nil
            ) == nil
        )
        #expect(
            SettingsCatalog.makePane(
                url: settingsURL,
                info: info(allowsURLScheme: false),
                localizedInfo: nil
            ) == nil
        )
        #expect(
            SettingsCatalog.makePane(
                url: settingsURL,
                info: info(allowsURLScheme: nil),
                localizedInfo: nil
            ) == nil
        )
    }

    @Test func filterDropsExcludedPanes() {
        let excluded = [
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

        for bundleIdentifier in excluded {
            #expect(
                SettingsCatalog.makePane(
                    url: settingsURL,
                    info: info(bundleIdentifier: bundleIdentifier),
                    localizedInfo: nil
                ) == nil,
                "bundle: \(bundleIdentifier)"
            )
        }
    }

    @Test func namesPreferLocalizedDisplayThenRawDisplayThenBundleName() {
        let localized = SettingsCatalog.makePane(
            url: settingsURL,
            info: info(displayName: "Raw Display", bundleName: "Bundle Name"),
            localizedInfo: ["CFBundleDisplayName": "Localized Display"]
        )
        #expect(localized?.name == "Localized Display")

        let emptyLocalized = SettingsCatalog.makePane(
            url: settingsURL,
            info: info(displayName: "Raw Display", bundleName: "Bundle Name"),
            localizedInfo: ["CFBundleDisplayName": ""]
        )
        #expect(emptyLocalized?.name == "Raw Display")

        let raw = SettingsCatalog.makePane(
            url: settingsURL,
            info: info(displayName: "Raw Display", bundleName: "Bundle Name"),
            localizedInfo: nil
        )
        #expect(raw?.name == "Raw Display")

        let bundleName = SettingsCatalog.makePane(
            url: settingsURL,
            info: info(displayName: nil, bundleName: "Bundle Name"),
            localizedInfo: nil
        )
        #expect(bundleName?.name == "Bundle Name")
    }

    @Test func batteryUsesHardcodedName() {
        let battery = SettingsCatalog.makePane(
            url: settingsURL,
            info: info(
                bundleIdentifier: "com.apple.Battery-Settings.extension",
                displayName: "PowerPreferences"
            ),
            localizedInfo: nil
        )

        #expect(battery?.name == "Battery")
    }
}
