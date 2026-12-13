import AppKit

/// A copy of the general pasteboard taken before Heycast puts snippet text on
/// it, so the user's own clipboard comes back after the paste.
///
/// Items are copied by data, not by reference: writing new contents
/// invalidates the pasteboard's own items.
///
/// `@unchecked Sendable` because `NSPasteboardItem` is not, but every
/// instance is captured and restored on the main thread only.
struct ClipboardSnapshot: @unchecked Sendable {
    private let items: [NSPasteboardItem]

    static func capture(from pasteboard: NSPasteboard = .general) -> ClipboardSnapshot {
        let copied = (pasteboard.pasteboardItems ?? []).map { item in
            let copy = NSPasteboardItem()
            for type in item.types {
                if let data = item.data(forType: type) {
                    copy.setData(data, forType: type)
                }
            }
            return copy
        }
        return ClipboardSnapshot(items: copied)
    }

    /// Puts the snapshot back, but only while the pasteboard still holds what
    /// Heycast wrote. A user copy or another app's write in between wins: the
    /// restore must never clobber newer content.
    func restore(
        to pasteboard: NSPasteboard = .general,
        ifChangeCountIs expectedChangeCount: Int
    ) {
        guard pasteboard.changeCount == expectedChangeCount else { return }
        pasteboard.clearContents()
        if !items.isEmpty {
            pasteboard.writeObjects(items)
        }
    }
}

/// Puts snippet output on the pasteboard: plain text alone, or plain text
/// plus an HTML flavor in one item, so one write is one `changeCount` step
/// and plain-text destinations still get the text as written.
enum SnippetPasteboard {
    /// `html` is nil for `format: text` snippets.
    static func write(
        _ text: String,
        html: String?,
        to pasteboard: NSPasteboard = .general
    ) {
        pasteboard.clearContents()

        guard let html else {
            pasteboard.setString(text, forType: .string)
            return
        }

        let item = NSPasteboardItem()
        item.setString(text, forType: .string)
        item.setString(htmlDocument(html), forType: .html)
        pasteboard.writeObjects([item])
    }

    private static func htmlDocument(_ fragment: String) -> String {
        "<!doctype html><html><head><meta charset=\"utf-8\"></head><body>\(fragment)</body></html>"
    }
}
