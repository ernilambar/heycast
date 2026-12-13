import Foundation
import Testing

@testable import Heycast

private let snippetURL = URL(fileURLWithPath: "/tmp/heycast-tests/script.md")

private func inline(_ body: String) -> Snippet {
    Snippet(keyword: ";s", name: "Script", body: body, url: snippetURL, source: .inlineScript)
}

@Suite struct SnippetScriptParsingTests {
    @Test func typeScriptMakesAnInlineScript() {
        let snippet = SnippetLibrary.parse(
            "---\nkeyword: ;dns\ntype: script\n---\necho hi\n",
            url: snippetURL
        )

        #expect(snippet?.source == .inlineScript)
        #expect(snippet?.body == "echo hi\n")
    }

    @Test func scriptPathNeedsNoBody() {
        let snippet = SnippetLibrary.parse(
            "---\nkeyword: ;dns\nscript: /usr/local/bin/dns\n---\n",
            url: snippetURL
        )

        #expect(snippet?.source == .scriptFile(URL(fileURLWithPath: "/usr/local/bin/dns")))
    }

    @Test func scriptPathExpandsTilde() {
        let snippet = SnippetLibrary.parse(
            "---\nkeyword: ;dns\nscript: ~/bin/dns.py\n---\n",
            url: snippetURL
        )

        let home = FileManager.default.homeDirectoryForCurrentUser
        #expect(snippet?.source == .scriptFile(home.appendingPathComponent("bin/dns.py").standardizedFileURL))
    }

    @Test func relativeScriptPathResolvesAgainstSnippetFolder() {
        let snippet = SnippetLibrary.parse(
            "---\nkeyword: ;dns\nscript: scripts/dns.sh\n---\n",
            url: snippetURL
        )

        #expect(snippet?.source == .scriptFile(URL(fileURLWithPath: "/tmp/heycast-tests/scripts/dns.sh")))
    }

    @Test func unknownTypeIsSkipped() {
        #expect(
            SnippetLibrary.parse("---\nkeyword: ;x\ntype: macro\n---\nBody\n", url: snippetURL) == nil
        )
    }

    @Test func plainSnippetsStayText() {
        let snippet = SnippetLibrary.parse("---\nkeyword: ;x\n---\nBody\n", url: snippetURL)
        #expect(snippet?.source == .text)
        #expect(snippet?.isScript == false)
    }

    @Test func formatDefaultsToText() {
        let snippet = SnippetLibrary.parse("---\nkeyword: ;x\n---\nBody\n", url: snippetURL)
        #expect(snippet?.format == .text)
    }

    @Test func formatHTMLIsParsed() {
        let snippet = SnippetLibrary.parse("---\nkeyword: ;x\nformat: \"HTML\"\n---\n<b>Body</b>\n", url: snippetURL)
        #expect(snippet?.format == .html)
        #expect(snippet?.source == .text)
    }

    @Test func unknownFormatIsInvalid() {
        let result = SnippetLibrary.validate("---\nkeyword: ;x\nformat: Markdown\n---\nBody\n", url: snippetURL)
        #expect(result == .failure(.unknownFormat("markdown")))
        #expect(SnippetParseError.unknownFormat("markdown").reason == "Unknown format “markdown”. Use text or html.")
    }

    @Test func inlineScriptHonorsFormat() {
        let snippet = SnippetLibrary.parse(
            "---\nkeyword: ;dns\ntype: script\nformat: html\n---\necho hi\n",
            url: snippetURL
        )
        #expect(snippet?.source == .inlineScript)
        #expect(snippet?.format == .html)
    }

    @Test func scriptPathHonorsFormat() {
        let snippet = SnippetLibrary.parse(
            "---\nkeyword: ;dns\nscript: /usr/local/bin/dns\nformat: html\n---\n",
            url: snippetURL
        )
        #expect(snippet?.source == .scriptFile(URL(fileURLWithPath: "/usr/local/bin/dns")))
        #expect(snippet?.format == .html)
    }

    @Test func scriptPathWithUnknownFormatIsInvalid() {
        #expect(
            SnippetLibrary.validate(
                "---\nkeyword: ;dns\nscript: /usr/local/bin/dns\nformat: rtf\n---\n",
                url: snippetURL
            ) == .failure(.unknownFormat("rtf"))
        )
    }
}

@Suite struct SnippetRunnerTests {
    @Test func textFormatHasNoHTMLFlavor() async throws {
        let snippet = Snippet(keyword: ";t", name: "T", body: "<b>Body</b>", url: snippetURL)
        #expect(try await SnippetRunner.output(for: snippet) == .init(text: "<b>Body</b>", html: nil))
    }

    @Test func htmlScriptOutputIsBothFlavorsVerbatim() async throws {
        var snippet = inline("printf '<p>a &amp; b</p>'")
        snippet.format = .html
        #expect(
            try await SnippetRunner.output(for: snippet)
                == .init(text: "<p>a &amp; b</p>", html: "<p>a &amp; b</p>")
        )
    }

    @Test func textSnippetsReturnTheBodyVerbatim() async throws {
        let snippet = Snippet(keyword: ";t", name: "T", body: "Body\n", url: snippetURL)
        #expect(try await SnippetRunner.resolve(snippet) == "Body\n")
    }

    @Test func textSnippetsExpandPlaceholdersWhenResolved() async throws {
        let snippet = Snippet(
            keyword: ";now",
            name: "Now",
            body: "{date} {time} {uuid}",
            url: snippetURL
        )
        let output = try await SnippetRunner.resolve(snippet)
        let parts = output.split(separator: " ")

        #expect(parts.count == 3)
        #expect(parts[0].count == 10) // yyyy-MM-dd
        #expect(parts[1].count == 5) // HH:mm
        #expect(UUID(uuidString: String(parts[2])) != nil)
    }

    @Test func scriptsDoNotExpandPlaceholders() async throws {
        #expect(try await SnippetRunner.resolve(inline("printf '{date}'")) == "{date}")
    }

    @Test func inlineScriptWithoutShebangRunsInZsh() async throws {
        let output = try await SnippetRunner.resolve(inline("print -r -- ${ZSH_VERSION:+zsh}\n"))
        #expect(output == "zsh")
    }

    @Test func shebangPicksTheInterpreter() async throws {
        let output = try await SnippetRunner.resolve(inline("\n#!/usr/bin/perl\nprint \"perl\\n\";\n"))
        #expect(output == "perl")
    }

    @Test func onlyOneTrailingNewlineIsStripped() async throws {
        let output = try await SnippetRunner.resolve(inline("printf 'a\\n\\n'"))
        #expect(output == "a\n")
    }

    @Test func multilineOutputIsKept() async throws {
        let output = try await SnippetRunner.resolve(inline("cat <<EOF\nHi,\n\nRegards,\nEOF\n"))
        #expect(output == "Hi,\n\nRegards,")
    }

    @Test func nonZeroExitFailsWithStderr() async {
        do {
            _ = try await SnippetRunner.resolve(inline("echo nope >&2\nexit 3\n"))
            Issue.record("expected failure")
        } catch let failure as SnippetRunner.Failure {
            #expect(failure.description == "exited with status 3: nope")
        } catch {
            Issue.record("unexpected error \(error)")
        }
    }

    @Test func emptyOutputFails() async {
        await #expect(throws: SnippetRunner.Failure.self) {
            try await SnippetRunner.resolve(inline("true\n"))
        }
    }

    @Test func slowScriptsTimeOut() async {
        let started = Date()
        do {
            _ = try await SnippetRunner.resolve(inline("sleep 10\n"), timeout: 0.3)
            Issue.record("expected timeout")
        } catch let failure as SnippetRunner.Failure {
            #expect(failure.description == "timed out")
        } catch {
            Issue.record("unexpected error \(error)")
        }
        #expect(Date().timeIntervalSince(started) < 3)
    }

    @Test func scriptFileRunsAndMissingFileFails() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("heycast-runner-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let file = directory.appendingPathComponent("hello.sh")
        try "#!/bin/sh\necho hello\n".write(to: file, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: file.path)

        let snippet = Snippet(keyword: ";h", name: "H", body: "", url: snippetURL, source: .scriptFile(file))
        #expect(try await SnippetRunner.resolve(snippet) == "hello")

        let missing = Snippet(
            keyword: ";m", name: "M", body: "", url: snippetURL,
            source: .scriptFile(directory.appendingPathComponent("missing.sh"))
        )
        await #expect(throws: SnippetRunner.Failure.self) {
            try await SnippetRunner.resolve(missing)
        }
    }
}

@Suite struct SnippetOwnershipTests {
    private func file(mode: Int) throws -> (URL, URL) {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("heycast-owner-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("snippet.md")
        try "---\nkeyword: ;s\ntype: script\n---\necho ok\n".write(to: url, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: mode], ofItemAtPath: url.path)
        return (directory, url)
    }

    @Test func privateFilePasses() async throws {
        let (directory, url) = try file(mode: 0o644)
        defer { try? FileManager.default.removeItem(at: directory) }

        let snippet = Snippet(keyword: ";s", name: "S", body: "echo ok\n", url: url, source: .inlineScript)
        #expect(try await SnippetRunner.resolve(snippet) == "ok")
    }

    @Test func groupWritableSnippetIsRefused() async throws {
        let (directory, url) = try file(mode: 0o664)
        defer { try? FileManager.default.removeItem(at: directory) }

        let snippet = Snippet(keyword: ";s", name: "S", body: "echo ok\n", url: url, source: .inlineScript)
        do {
            _ = try await SnippetRunner.resolve(snippet)
            Issue.record("expected refusal")
        } catch let failure as SnippetRunner.Failure {
            #expect(failure.description.hasSuffix("is writable by group or others"))
        }
    }

    @Test func worldWritableScriptFileIsRefused() async throws {
        let (directory, url) = try file(mode: 0o644)
        defer { try? FileManager.default.removeItem(at: directory) }

        let script = directory.appendingPathComponent("run.sh")
        try "#!/bin/sh\necho ok\n".write(to: script, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o777], ofItemAtPath: script.path)

        let snippet = Snippet(keyword: ";s", name: "S", body: "", url: url, source: .scriptFile(script))
        await #expect(throws: SnippetRunner.Failure.self) {
            try await SnippetRunner.resolve(snippet)
        }
    }

    @Test func rootOwnedFilesPass() throws {
        try SnippetRunner.checkOwnership(of: URL(fileURLWithPath: "/bin/sh"))
    }
}

@Suite struct LoginShellPathTests {
    /// A stand-in for `$SHELL` that ignores `-l -c …` and runs `body`.
    private func fakeShell(_ body: String) throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("heycast-shell-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let shell = directory.appendingPathComponent("shell")
        try "#!/bin/sh\n\(body)\n".write(to: shell, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: shell.path)
        return shell
    }

    @Test func readsThePathTheShellPrints() throws {
        let shell = try fakeShell("printf /fake/bin")
        defer { try? FileManager.default.removeItem(at: shell.deletingLastPathComponent()) }
        #expect(SnippetRunner.loginShellPath(shell: shell.path) == "/fake/bin")
    }

    @Test func hangingShellFallsBackWithinTheBound() throws {
        let shell = try fakeShell("sleep 10")
        defer { try? FileManager.default.removeItem(at: shell.deletingLastPathComponent()) }

        let start = Date()
        #expect(SnippetRunner.loginShellPath(shell: shell.path, timeout: 0.3) == nil)
        #expect(Date().timeIntervalSince(start) < 3)
    }

    @Test func backgroundChildHoldingStdoutDoesNotBlock() throws {
        let shell = try fakeShell("sleep 10 &\nprintf /fake/bin")
        defer { try? FileManager.default.removeItem(at: shell.deletingLastPathComponent()) }

        let start = Date()
        #expect(SnippetRunner.loginShellPath(shell: shell.path, timeout: 2) == "/fake/bin")
        #expect(Date().timeIntervalSince(start) < 2)
    }
}
