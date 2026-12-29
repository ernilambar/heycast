# Heycast

<img src="Resources/AppIcon.svg" width="128" alt="Heycast">

A menu-bar launcher for everyday Mac work: one shortcut opens apps, pastes
snippets and snaps windows. Small, native, local-first — plain files, no
account, no telemetry.

[![Latest release](https://img.shields.io/github/v/release/ernilambar/heycast?style=flat&logo=github&label=release&color=007ec6)](https://github.com/ernilambar/heycast/releases/latest)
[![CI](https://img.shields.io/github/actions/workflow/status/ernilambar/heycast/ci.yml?branch=main&style=flat&logo=github&label=CI)](https://github.com/ernilambar/heycast/actions/workflows/ci.yml)
![macOS 15 or later, Apple Silicon](https://img.shields.io/badge/macOS%2015%2B-Apple%20Silicon-007ec6?style=flat&logo=apple)
[![License](https://img.shields.io/github/license/ernilambar/heycast?style=flat&label=License&color=007ec6)](LICENSE)

![The palette filtering applications as you type](docs/palette.png)

## What it does

- **Launch apps.** `⌥Space`, a few letters, `↩`. Reads `/Applications`,
  `/System/Applications` and `~/Applications` and rescans on every open.
- **Open System Settings panes.** Type a pane name such as `Bluetooth` or
  `wifi`, then `↩`.
- **Paste snippets.** `⌥⇧Space` filters snippets only. Type a keyword in any
  app to expand it in place, or pick it from the palette.
- **Arrange windows.** `⌃⌥` plus an arrow snaps a half, `⌃⌥↩` maximizes,
  `⌃⌥C` centers.

## Install

Requires macOS 15+ on Apple silicon and Homebrew 7+.

```sh
brew trust ernilambar/tap
brew install --cask ernilambar/tap/heycast
```

Both commands are required: the app is not notarized, and the tap is the only
supported install. Upgrade with `brew upgrade --cask heycast`; remove
everything with `brew uninstall --zap --cask heycast`.

## Use

- Click the menu-bar item, left or right, for Settings, "Permissions…",
  "About Heycast" and the Window submenu. Settings, Permissions and About open
  one window and jump to their tab.
- `↑`/`↓` moves, `↩` opens the selected app, pastes the snippet or runs the
  command, `esc` closes. On a row, `⌘↩` reveals the file, `⌥⌘C` copies its
  path, `⌥⌘B` copies an app's bundle identifier.
- Type `Sleep`, `Open Settings`, `Open Permissions`, `Open Config` or
  `Quit Heycast` to run a built-in command.
- All shortcuts are configurable; see [docs/keymaps.md](docs/keymaps.md).
  Search ranks frequent and recent apps higher; see [docs/palette.md](docs/palette.md).

## Snippets

A snippet is a Markdown file with a `keyword` in the front matter and the text
to paste below. `{date}`, `{time}`, `{clipboard}` and `{uuid}` fill in at paste
time; the previous clipboard is restored afterwards. Use `type: script` or
`script: <path>` to paste a script's output instead, and `format: html` to
paste rich text into editors that accept HTML. Full reference:
[docs/snippets.md](docs/snippets.md). For AI agents writing snippets:
[docs/snippets-agents.md](docs/snippets-agents.md).

```markdown
---
keyword: ;sig
name: Email signature
---

Best regards,
Nilambar Sharma
```

## Settings

The menu-bar item's Settings, Permissions and About items open one window with
five tabs: General, Shortcuts, Snippets, Permissions and About. Selecting an
item switches to its tab instead of opening another window.

The settings tabs record shortcuts, pick the snippets folder and turn Launch at
Login on or off. Changes apply immediately. "Use Default" clears a custom
snippets folder; the folder itself is created automatically, so keep it empty
for no snippets. "Show Menu Bar Icon" hides the menu-bar item; to get back to
Settings, open Heycast again or run `Open Settings` from the palette. The
shared footer has "Reveal" and "Edit Config…"; the latter opens `config.json`
for keys without a UI.

All files live in `~/Library/Application Support/net.nilambar.heycast/`; the
only config keys so far are `keymaps` (empty string disables an action),
`snippetsDirectory` and `showMenuBarIcon` (`false` hides the icon).

## Privacy

No telemetry: Heycast makes no network calls — no analytics, crash reporting,
install ID or account. Script snippets run only the code you wrote, including
any network access it contains.

## Permissions

One grant: **Accessibility**, for pasting/expanding snippets and moving other
windows. The Permissions tab shows the current status and offers **Ask for
Access** or **Open System Settings**. It is opened the first time a blocked
snippet paste or window command needs the grant, never at launch, and from
"Permissions…" in the menu-bar item.

If Heycast is running outside `/Applications`, the tab warns to move it before
granting: macOS ties Accessibility and Login Items to the bundle path, so a
later move invalidates the grant. Typed-keyword expansion has no failure
callback, so it waits silently until the grant exists.

## License

[MIT](LICENSE) © 2026 [Nilambar Sharma](https://www.nilambar.net)
