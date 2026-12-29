import Foundation
import Testing

@testable import Heycast

private func app(_ name: String) -> LaunchableApp {
    LaunchableApp(
        url: URL(fileURLWithPath: "/Applications/\(name).app"),
        name: name,
        bundleIdentifier: name
    )
}

private func snippet(_ keyword: String, name: String? = nil) -> Snippet {
    Snippet(
        keyword: keyword,
        name: name ?? keyword,
        body: "Body of \(keyword)",
        url: URL(fileURLWithPath: "/tmp/\(keyword.replacingOccurrences(of: ";", with: "")).md")
    )
}

private func pane(_ name: String, bundle: String) -> SettingsPane {
    SettingsPane(
        bundleIdentifier: bundle,
        name: name,
        url: URL(fileURLWithPath: "/System/Library/ExtensionKit/Extensions/\(bundle).appex")
    )
}

@Suite struct PaletteSearchTests {
    @Test func exactKeywordBeatsPrefixMatchingApplication() {
        let ranked = PaletteSearch.rank(
            applications: [app("Signal")],
            snippets: [snippet("sig")],
            matching: "sig"
        )

        #expect(ranked.map(\.title) == ["sig", "Signal"])
    }

    @Test func snippetMatchesByKeywordOrName() {
        let snippets = [snippet(";delay", name: "Auto-update Delay")]

        for query in [";delay", ";del", "delay", "DELAY", "auto", "Auto-update", "aud"] {
            #expect(
                PaletteSearch.rank(applications: [], snippets: snippets, matching: query)
                    .map(\.title) == ["Auto-update Delay"],
                "query: \(query)"
            )
        }
    }

    @Test func exactKeywordOutranksNameMatches() {
        let ranked = PaletteSearch.rank(
            applications: [],
            snippets: [
                snippet(";rdelay", name: "Delay Removed"),
                snippet(";delay", name: "Auto-update Delay"),
            ],
            matching: ";delay"
        )

        #expect(ranked.map(\.title) == ["Auto-update Delay", "Delay Removed"])
    }

    @Test func invalidSnippetsTrailResultsAndMatchByFilename() {
        let issue = InvalidSnippet(
            url: URL(fileURLWithPath: "/tmp/broken-note.md"),
            reason: "The body is empty."
        )

        let ranked = PaletteSearch.rank(
            applications: [],
            snippets: [snippet(";sig")],
            invalidSnippets: [issue],
            matching: ";sig"
        )
        #expect(ranked.map(\.title) == [";sig"])

        let unfiltered = PaletteSearch.rank(
            applications: [],
            snippets: [snippet(";sig")],
            invalidSnippets: [issue],
            matching: ""
        )
        #expect(unfiltered.map(\.title) == [";sig", "broken-note"])

        let byName = PaletteSearch.rank(
            applications: [],
            snippets: [],
            invalidSnippets: [issue],
            matching: "broken"
        )
        #expect(byName.map(\.title) == ["broken-note"])
        #expect(byName.first?.invalidSnippet?.reason == "The body is empty.")
    }

    @Test func emptyQueryKeepsUsageOrderThenListsSnippets() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let usage = UsageRanking(
            entries: ["Zulu": AppUsage(launchCount: 2, lastLaunched: now)],
            now: now
        )

        let ranked = PaletteSearch.rank(
            applications: [app("Alpha"), app("Zulu")],
            snippets: [snippet(";sig"), snippet(";notes")],
            matching: "   ",
            usage: usage
        )

        #expect(ranked.map(\.title) == ["Zulu", "Alpha", ";notes", ";sig"])
    }

    @Test func commandsMatchByName() {
        let ranked = PaletteSearch.rank(
            applications: [],
            snippets: [],
            commands: PaletteCommand.allCases,
            matching: "sleep"
        )

        #expect(ranked.map(\.title) == ["Sleep"])
        #expect(ranked.first?.command == .sleep)
    }

    @Test func commandsFollowResultsWithoutQuery() {
        let ranked = PaletteSearch.rank(
            applications: [],
            snippets: [snippet(";sig")],
            commands: PaletteCommand.allCases,
            matching: ""
        )

        #expect(
            ranked.map(\.title)
                == [";sig", "Open Config", "Open Permissions", "Open Settings", "Quit Heycast", "Sleep"]
        )
    }

    @Test func unmatchedSnippetsAreFilteredOut() {
        let ranked = PaletteSearch.rank(
            applications: [],
            snippets: [snippet(";sig")],
            matching: "zzz"
        )

        #expect(ranked.isEmpty)
    }

    @Test func wifiMatchesNonBreakingHyphenAndRanksExact() {
        let wifi = pane("Wi\u{2011}Fi", bundle: "com.apple.wifi-settings-extension")
        let networks = pane("Wi\u{2011}Fi Networks", bundle: "com.example.wifi-networks")

        for query in ["wifi", "wi-fi"] {
            let ranked = PaletteSearch.rank(
                applications: [],
                snippets: [],
                settingsPanes: [networks, wifi],
                matching: query
            )

            #expect(ranked.first?.settingsPane == wifi, "query: \(query)")
        }
    }

    @Test func emptyQueryReturnsNoSettingsPanes() {
        let ranked = PaletteSearch.rank(
            applications: [],
            snippets: [],
            settingsPanes: [pane("Wi-Fi", bundle: "com.apple.wifi-settings-extension")],
            matching: "   "
        )

        #expect(ranked.isEmpty)
    }

    @Test func usageOutranksSettingsPaneInSameTier() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let usage = UsageRanking(
            entries: ["Sound": AppUsage(launchCount: 1, lastLaunched: now)],
            now: now
        )

        let ranked = PaletteSearch.rank(
            applications: [app("Sound")],
            snippets: [],
            settingsPanes: [pane("Sound", bundle: "com.apple.Sound-Settings.extension")],
            matching: "sound",
            usage: usage
        )

        #expect(ranked.map(\.title) == ["Sound", "Sound"])
        #expect(ranked.first?.application != nil)
        #expect(ranked.last?.settingsPane != nil)
    }
}
