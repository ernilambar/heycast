import Foundation
import Testing

@testable import Heycast

private func temporaryDirectory() throws -> URL {
    let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent("heycast-config-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    return directory
}

@Suite struct AppConfigTests {
    @Test func missingFileHasNoSettings() {
        let missing = URL(fileURLWithPath: "/nonexistent-heycast/config.json")
        let config = AppConfig.load(from: missing)
        #expect(config.snippetsDirectory == nil)
        #expect(config.keymaps == nil)
        #expect(config.resolvedKeymap() == .default)
    }

    @Test func readsOnlyTheKnownKeys() throws {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let file = directory.appendingPathComponent("config.json")
        try #"{"keymaps":{"palette":"cmd+shift+k","snippets":"alt+s"},"snippetsDirectory":"/tmp/snippets","unrelated":true}"#
            .write(to: file, atomically: true, encoding: .utf8)

        let config = AppConfig.load(from: file)
        let keymap = config.resolvedKeymap()
        #expect(config.snippetsDirectory == "/tmp/snippets")
        #expect(config.keymaps == ["palette": "cmd+shift+k", "snippets": "alt+s"])
        #expect(keymap[.palette]?.keyName == "K")
        #expect(keymap[.snippets]?.keyName == "S")
    }

    @Test func unreadableFileFallsBackToDefaults() throws {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let file = directory.appendingPathComponent("config.json")
        try #"{"#.write(to: file, atomically: true, encoding: .utf8)
        let config = AppConfig.load(from: file)
        #expect(config.snippetsDirectory == nil)
        #expect(config.keymaps == nil)
        #expect(config.resolvedKeymap() == .default)
    }

    @Test func unreadableFileIsReportedAsFailure() throws {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let file = directory.appendingPathComponent("config.json")
        try #"{"#.write(to: file, atomically: true, encoding: .utf8)
        #expect(throws: (any Error).self) { try AppConfig.loadResult(from: file).get() }
    }

    @Test func saveRefusesToOverwriteMalformedFile() throws {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let file = directory.appendingPathComponent("config.json")
        for original in [
            #"{"keymaps":{"palette":"cmd+k"},"futureSetting":true"#,
            #"{"keymaps":5,"futureSetting":true}"#,
        ] {
            try original.write(to: file, atomically: true, encoding: .utf8)
            #expect(throws: AppConfig.SaveError.self) {
                try AppConfig.save(keymaps: ["palette": "alt+space"], snippetsDirectory: nil, showMenuBarIcon: true, at: file)
            }
            #expect(try String(contentsOf: file, encoding: .utf8) == original)
        }
    }

    @Test func absolutePathIsCreated() throws {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let target = directory.appendingPathComponent("library", isDirectory: true)
        let resolved = AppConfig(snippetsDirectory: target.path)
            .snippetsDirectoryURL(configURL: directory.appendingPathComponent("config.json"))

        var isDirectory: ObjCBool = false
        #expect(resolved.standardizedFileURL.path == target.standardizedFileURL.path)
        #expect(FileManager.default.fileExists(atPath: target.path, isDirectory: &isDirectory))
        #expect(isDirectory.boolValue)
    }

    @Test func relativePathResolvesAgainstConfigDirectory() throws {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let resolved = AppConfig(snippetsDirectory: "nested/snippets")
            .snippetsDirectoryURL(configURL: directory.appendingPathComponent("config.json"))
        let expected = directory.appendingPathComponent("nested/snippets", isDirectory: true)

        #expect(resolved.standardizedFileURL.path == expected.standardizedFileURL.path)
        #expect(FileManager.default.fileExists(atPath: expected.path))
    }

    @Test func prepareForEditingSeedsTemplateOnce() throws {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let file = directory.appendingPathComponent("config.json")
        #expect(try AppConfig.prepareForEditing(at: file) == file)
        let seeded = AppConfig.load(from: file)
        // Nothing pinned, so a future release can change any default.
        #expect(seeded.snippetsDirectory == nil)
        #expect(seeded.keymaps == [:])
        #expect(seeded.resolvedKeymap() == .default)
        let text = try String(contentsOf: file, encoding: .utf8)
        #expect(text.contains("_comment"))
        for action in KeymapAction.allCases {
            #expect(text.contains(action.rawValue))
        }

        try #"{"snippetsDirectory":"custom"}"#
            .write(to: file, atomically: true, encoding: .utf8)
        _ = try AppConfig.prepareForEditing(at: file)
        #expect(AppConfig.load(from: file).snippetsDirectory == "custom")
    }

    @Test func savePreservesUnknownKeysAndRoundTrips() throws {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let file = directory.appendingPathComponent("config.json")
        try #"{"_comment":"keep me","unrelated":{"nested":true},"keymaps":{"palette":"cmd+k"}}"#
            .write(to: file, atomically: true, encoding: .utf8)

        try AppConfig.save(
            keymaps: ["palette": "alt+space", "snippets": ""],
            snippetsDirectory: "/tmp/snippets",
            showMenuBarIcon: true,
            at: file
        )

        let config = AppConfig.load(from: file)
        #expect(config.keymaps == ["palette": "alt+space", "snippets": ""])
        #expect(config.snippetsDirectory == "/tmp/snippets")
        #expect(config.resolvedKeymap()[.palette] == .default)
        #expect(config.resolvedKeymap()[.snippets] == nil)

        let object = try JSONSerialization.jsonObject(
            with: Data(contentsOf: file)
        ) as? [String: Any]
        #expect(object?["_comment"] as? String == "keep me")
        #expect((object?["unrelated"] as? [String: Any])?["nested"] as? Bool == true)
    }

    @Test func menuBarIconKeyIsWrittenOnlyWhenHidden() throws {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let file = directory.appendingPathComponent("config.json")
        try AppConfig.save(keymaps: [:], snippetsDirectory: nil, showMenuBarIcon: false, at: file)
        #expect(AppConfig.load(from: file).showMenuBarIcon == false)

        try AppConfig.save(keymaps: [:], snippetsDirectory: nil, showMenuBarIcon: true, at: file)
        #expect(AppConfig.load(from: file).showMenuBarIcon == nil)
    }
}
