import Foundation
import Testing

@testable import Heycast

@Suite @MainActor struct SettingsModelTests {
    private func makeModel(
        applied: @escaping () -> Void = {}
    ) throws -> (SettingsModel, URL) {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("heycast-settings-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        let snippets = directory.appendingPathComponent("snippets", isDirectory: true)
        try FileManager.default.createDirectory(at: snippets, withIntermediateDirectories: true)

        let model = SettingsModel(
            configURL: directory.appendingPathComponent("config.json"),
            snippetsDirectory: { snippets },
            registrationIssues: { [:] },
            systemReservations: { SystemShortcuts.reservations(from: nil) },
            onApply: applied
        )
        return (model, directory)
    }

    @Test func changingAShortcutWritesConfigAndApplies() throws {
        var applied = 0
        let (model, directory) = try makeModel { applied += 1 }
        defer { try? FileManager.default.removeItem(at: directory) }

        model.reload()
        #expect(model.shortcut(for: .palette) == .default)

        model.setShortcut(HotKey.parse("ctrl+alt+k"), for: .palette)

        #expect(applied == 1)
        let saved = AppConfig.load(from: directory.appendingPathComponent("config.json"))
        #expect(saved.keymaps?["palette"] == "ctrl+alt+k")
        #expect(saved.resolvedKeymap()[.palette]?.displayString == "⌃⌥K")
    }

    @Test func removingAShortcutWritesAnEmptyBinding() throws {
        let (model, directory) = try makeModel()
        defer { try? FileManager.default.removeItem(at: directory) }

        model.reload()
        model.setShortcut(nil, for: .snippets)

        let saved = AppConfig.load(from: directory.appendingPathComponent("config.json"))
        #expect(saved.keymaps?["snippets"] == "")
        #expect(saved.resolvedKeymap()[.snippets] == nil)
    }

    @Test func useDefaultSnippetsDirectoryDropsTheOverride() throws {
        let (model, directory) = try makeModel()
        defer { try? FileManager.default.removeItem(at: directory) }

        let configURL = directory.appendingPathComponent("config.json")
        let custom = directory.appendingPathComponent("snippets", isDirectory: true)
        try #"{"snippetsDirectory":"\#(custom.path)"}"#
            .write(to: configURL, atomically: true, encoding: .utf8)

        model.reload()
        #expect(model.isUsingDefaultSnippetsDirectory == false)

        model.useDefaultSnippetsDirectory()

        let saved = AppConfig.load(from: configURL)
        #expect(saved.snippetsDirectory == nil)
        #expect(model.isUsingDefaultSnippetsDirectory)
    }

    @Test func savingAShortcutDoesNotPinTheDefaultSnippetsFolder() throws {
        let (model, directory) = try makeModel()
        defer { try? FileManager.default.removeItem(at: directory) }

        model.reload()
        model.setShortcut(HotKey.parse("ctrl+alt+k"), for: .palette)

        let saved = AppConfig.load(from: directory.appendingPathComponent("config.json"))
        #expect(saved.snippetsDirectory == nil)
    }

    @Test func togglingTheMenuBarIconWritesConfigAndApplies() throws {
        var applied = 0
        let (model, directory) = try makeModel { applied += 1 }
        defer { try? FileManager.default.removeItem(at: directory) }

        let configURL = directory.appendingPathComponent("config.json")
        model.reload()
        #expect(model.showsMenuBarIcon)

        model.setShowsMenuBarIcon(false)
        #expect(applied == 1)
        #expect(AppConfig.load(from: configURL).showMenuBarIcon == false)

        model.setShowsMenuBarIcon(true)
        #expect(applied == 2)
        #expect(AppConfig.load(from: configURL).showMenuBarIcon == nil)
    }

    @Test func savingAShortcutKeepsTheMenuBarIconHidden() throws {
        let (model, directory) = try makeModel()
        defer { try? FileManager.default.removeItem(at: directory) }

        let configURL = directory.appendingPathComponent("config.json")
        try #"{"showMenuBarIcon":false}"#
            .write(to: configURL, atomically: true, encoding: .utf8)

        model.reload()
        #expect(model.showsMenuBarIcon == false)
        model.setShortcut(HotKey.parse("ctrl+alt+k"), for: .palette)

        #expect(AppConfig.load(from: configURL).showMenuBarIcon == false)
    }

    @Test func systemOwnedShortcutIsReportedAsAnIssue() throws {
        let (model, directory) = try makeModel()
        defer { try? FileManager.default.removeItem(at: directory) }

        model.reload()
        model.setShortcut(HotKey.parse("cmd+space"), for: .palette)

        #expect(model.issues[.palette]?.contains("Spotlight") == true)
    }

    @Test func recordingAShortcutAnotherActionOwnsIsRejected() throws {
        var applied = 0
        let (model, directory) = try makeModel { applied += 1 }
        defer { try? FileManager.default.removeItem(at: directory) }

        model.reload()
        let paletteKey = try #require(model.shortcut(for: .palette))
        model.record(paletteKey, for: .snippets)

        #expect(applied == 0)
        #expect(model.shortcut(for: .snippets) == .snippetDefault)
        #expect(model.issues[.snippets]?.contains("Open Palette") == true)
    }

    @Test func invalidHandEditIsExplainedOnTheRow() throws {
        let (model, directory) = try makeModel()
        defer { try? FileManager.default.removeItem(at: directory) }

        try #"{"keymaps":{"palette":"ctl+space","bogus":"alt+b"}}"#
            .write(to: directory.appendingPathComponent("config.json"), atomically: true, encoding: .utf8)
        model.reload()

        #expect(model.shortcut(for: .palette) == .default)
        #expect(model.issues[.palette]?.contains("ctl+space") == true)
        #expect(model.configWarning?.contains("bogus") == true)
    }

    @Test func displayPathAbbreviatesOnlyTheHomeFolder() {
        let home = "/Users/ann"
        #expect(SettingsModel.displayPath(URL(fileURLWithPath: "/Users/ann/snips"), home: home) == "~/snips")
        #expect(SettingsModel.displayPath(URL(fileURLWithPath: "/Users/ann"), home: home) == "~")
        #expect(SettingsModel.displayPath(URL(fileURLWithPath: "/Users/ann2/snips"), home: home) == "/Users/ann2/snips")
    }
}
