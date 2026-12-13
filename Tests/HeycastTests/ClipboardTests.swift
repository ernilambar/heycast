import AppKit
import Testing

@testable import Heycast

@Suite @MainActor struct ClipboardTests {
    private func makePasteboard() -> NSPasteboard {
        NSPasteboard(name: NSPasteboard.Name("heycast-test-\(UUID().uuidString)"))
    }

    @Test func restoreBringsBackThePreviousClipboard() {
        let pasteboard = makePasteboard()
        pasteboard.clearContents()
        pasteboard.setString("original", forType: .string)

        let snapshot = ClipboardSnapshot.capture(from: pasteboard)
        pasteboard.clearContents()
        pasteboard.setString("snippet text", forType: .string)
        let snippetChangeCount = pasteboard.changeCount

        snapshot.restore(to: pasteboard, ifChangeCountIs: snippetChangeCount)

        #expect(pasteboard.string(forType: .string) == "original")
    }

    @Test func restoreLeavesNewerContentsAlone() {
        let pasteboard = makePasteboard()
        pasteboard.clearContents()
        pasteboard.setString("original", forType: .string)

        let snapshot = ClipboardSnapshot.capture(from: pasteboard)
        pasteboard.clearContents()
        pasteboard.setString("snippet text", forType: .string)
        let snippetChangeCount = pasteboard.changeCount

        pasteboard.clearContents()
        pasteboard.setString("copied later", forType: .string)
        snapshot.restore(to: pasteboard, ifChangeCountIs: snippetChangeCount)

        #expect(pasteboard.string(forType: .string) == "copied later")
    }

    @Test func textSnippetWritesOnlyPlainText() {
        let pasteboard = makePasteboard()
        SnippetPasteboard.write("<b>raw</b>", html: nil, to: pasteboard)

        #expect(pasteboard.string(forType: .string) == "<b>raw</b>")
        #expect(pasteboard.types?.contains(.html) == false)
    }

    @Test func htmlSnippetWritesPlainTextAndHTML() throws {
        let pasteboard = makePasteboard()
        SnippetPasteboard.write("<p>Namasté</p>", html: "<p>Namasté</p>", to: pasteboard)

        #expect(pasteboard.pasteboardItems?.count == 1)
        #expect(pasteboard.string(forType: .string) == "<p>Namasté</p>")
        let data = try #require(pasteboard.data(forType: .html))
        #expect(
            String(data: data, encoding: .utf8)
                == "<!doctype html><html><head><meta charset=\"utf-8\"></head><body><p>Namasté</p></body></html>"
        )
    }

    @Test func restoreFollowsAnHTMLWrite() {
        let pasteboard = makePasteboard()
        pasteboard.clearContents()
        pasteboard.setString("original", forType: .string)

        let snapshot = ClipboardSnapshot.capture(from: pasteboard)
        SnippetPasteboard.write("text", html: "<b>text</b>", to: pasteboard)
        let snippetChangeCount = pasteboard.changeCount

        snapshot.restore(to: pasteboard, ifChangeCountIs: snippetChangeCount)

        #expect(pasteboard.string(forType: .string) == "original")
        #expect(pasteboard.types?.contains(.html) == false)
    }
}
