# Snippets

A snippet is a Markdown file in the snippets folder: front matter, then body.
Having an AI agent write them? Give it [snippets-agents.md](snippets-agents.md).

```markdown
---
keyword: ;sig
name: Email signature
---

Best regards,
Nilambar
```

## Location

- Default: `snippets/` beside `usage.json`.
- Override with `snippetsDirectory` in the config. The path replaces the
  default entirely and is created if missing. `~` expands; a relative path
  resolves against the config file's directory; a symlinked folder works.
- A path that cannot be created is logged and ignored in favour of the default.
- **Use Default** in Settings → Snippets clears a custom path and returns to
  the default folder. The folder is created on demand and cannot be removed; an
  empty folder (no `.md` files) is how you have no snippets.
- Changing `snippetsDirectory` applies immediately: the Snippets tab writes the
  config, and the expander and palette follow the new folder without a relaunch.
- Flat folder: only top-level `.md` files load. Hidden files are ignored.
- Edits apply on the next palette open or folder change. No restart needed.

## Front matter

| Field     | Required | Meaning                                                                     |
| --------- | -------- | --------------------------------------------------------------------------- |
| `keyword` | Yes      | Trigger, e.g. `;sig`. Also searched in the palette                          |
| `name`    | No       | Title in the palette, also searched. Defaults to `keyword`                  |
| `type`    | No       | `text` (default) or `script`                                                |
| `script`  | No       | Path to an executable whose output is pasted. Overrides `type` and the body |
| `format`  | No       | `text` (default) or `html`; see [HTML snippets](#html-snippets)             |

- One `key: value` per line. Matching quotes around a value are removed.
- Files without front matter, without `keyword`, with an unknown `type` or
  `format`, or with an empty body (except `script:` snippets) are rejected.
  They are listed in the palette's snippets scope with the reason, so a typo
  is visible instead of a file that silently never fires.

## Placeholders

Text snippets expand these at paste time — the moment you press `↩` or finish
typing the keyword — not when the file is read:

| Placeholder   | Expands to                                            |
| ------------- | ----------------------------------------------------- |
| `{date}`      | Local date, ISO 8601: `2026-11-06`                    |
| `{time}`      | Local 24-hour time: `14:05`                           |
| `{clipboard}` | Current plain-text clipboard (empty if there is none) |
| `{uuid}`      | A new v4 UUID                                         |

```markdown
---
keyword: ;now
---

Logged at {date} {time}.
```

- `{{` and `}}` produce a literal `{` and `}`.
- An unknown `{name}` stays exactly as written and is logged once per run.
- Placeholders apply to text snippets only. Script output is pasted as
  printed.
- `{clipboard}` reads the clipboard at paste time, before Heycast writes the
  snippet text, and the previous clipboard is restored afterwards.
- In `format: html` snippets, `{clipboard}` is HTML-escaped (`&`, `<`, `>`,
  `"`) in the HTML flavor only; the plain flavor keeps the raw text. Its line
  breaks are not converted to `<br>`.

## Body

- Everything after the closing `---`, pasted exactly as written: leading
  blank lines and the final newline included.
- A body that is only whitespace counts as empty.

## HTML snippets

`format: html` pastes the body, or a script's output, as plain text plus an
HTML flavor. Rich-text editors take the HTML; terminals and plain text fields
get the text as written, tags included.

```markdown
---
keyword: ;update
format: html
---

<h2>Status update</h2>

<p>Your request has been <strong>received</strong>.</p>
```

- The body is a raw HTML fragment, not Markdown. Newlines are not converted
  and paragraphs are not inferred; write the tags.
- Works for text, `type: script` and `script: <path>` snippets.
- Script output goes into the HTML verbatim, so it must be valid HTML:
  escape `&`, `<` and `>` in text, e.g. `&amp;`.
- The editor's "paste as plain text" mode must be off, or it takes the plain
  flavor and the tags stay literal. In FreeScout: remove-format dropdown →
  Paste as plain text.

## Using snippets

| Way     | How                                                                   |
| ------- | --------------------------------------------------------------------- |
| Inline  | Type the keyword in any app. It is deleted and replaced with the text |
| Palette | `⌥Space` (everything) or `⌥⇧Space` (snippets only), select, `↩`       |

- In the palette, a snippet matches by keyword or name, like applications.
  The exact keyword ranks first.
- Invalid files appear after the working snippets in the snippets scope, with
  the reason. `⌘↩` reveals any snippet or invalid file in Finder; clicking an
  invalid row reveals it too.
- Keywords fire as soon as the last character is typed, even mid-word: `reject`
  fires inside `rejected`. Start them with a character like `;`.
- No keyword should contain another. `;reject` never fires inline while
  `;rejection` exists; use distinct names, or close them: `;reject;` and
  `;rejection;`. The palette still pastes both.
- Duplicate keywords are not reported, and only one fires inline.
- ⌘/⌃/⌥ shortcuts, arrows, return, tab and escape reset the typed buffer.
- Pasting types ⌘V into the target app, then restores your previous clipboard.
- Needs Accessibility. Without it, the palette still copies the text to the
  clipboard; inline expansion is off.

## Script snippets

The script's standard output is pasted instead of the body.

### Inline: `type: script`

The body is the script. The `#!` line picks the interpreter; without one it
runs with `/bin/zsh`. Leading blank lines before `#!` are ignored.

```markdown
---
keyword: ;today
name: Today
type: script
---

#!/usr/bin/env python3
import datetime
print(datetime.date.today().isoformat())
```

### External file: `script: <path>`

Runs an executable file; the body is ignored. `~` expands; a relative path
resolves against the snippets folder. The file needs `chmod +x` and a `#!`
line.

```markdown
---
keyword: ;ip
name: Public IP
script: ~/bin/public-ip.sh
---
```

`~/bin/public-ip.sh`:

```sh
#!/bin/sh
curl -fsS https://api.ipify.org
```

Make it executable once: `chmod +x ~/bin/public-ip.sh`.

Use inline for a few lines; use a file for anything you want to lint, test or
run from Terminal.

### Behavior

| Case                               | Result                                    |
| ---------------------------------- | ----------------------------------------- |
| Exit 0 with output                 | Output pasted, minus one trailing newline |
| Non-zero exit                      | Nothing pasted, beep, stderr logged       |
| Empty output or non-UTF-8          | Nothing pasted, beep                      |
| Runs longer than 5 s               | Killed, nothing pasted, beep              |
| You switch apps before it finishes | Nothing pasted, keyword kept, beep        |
| Inline trigger fails               | Typed keyword stays in place              |

- Runs in the background, so the keyboard never stalls.
- A failure also shows its reason briefly near the bottom of the screen.
- Reads the clipboard with `pbpaste`; it still holds what you copied, because
  the script runs before Heycast writes to it.
- Working directory is your home folder; stdin is empty.
- `PATH` comes from your login shell (`$SHELL -l`), so Homebrew tools resolve
  as in Terminal. `PATH` set only in `.zshrc` is not seen; set it in
  `.zprofile`.
- Script snippets show a terminal icon in the palette.

### Security

Typing a keyword runs code.

- **Scripts inherit Heycast's Accessibility grant.** A script can type,
  click and read other apps' windows through `osascript`/System Events.
- **Keep the snippets folder local and written only by you.** Never point
  `snippetsDirectory` at a shared, synced or cloned folder others can write
  to: their file would run the moment you type its keyword.
- **Output pasted into a terminal can run commands** if it contains a
  newline. Keep script output to what you expect to paste.
- **Treat clipboard input as untrusted.** Validate it; never `eval` it or pass
  it to `sh -c`.
- Keep side effects (network writes, file changes) out of snippet scripts;
  keywords can fire by accident.
- Heycast refuses to run a script when the snippet file or script file is
  owned by another user (root is allowed) or writable by group or others.
  The refusal is logged; fix it with `chmod go-w <file>`.
