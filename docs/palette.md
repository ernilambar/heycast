# Palette

## Index

- `.app` bundles under `/Applications`, `/System/Applications` and
  `~/Applications`, including symlinked bundles such as Safari.
- System Settings panes from `/System/Library/ExtensionKit/Extensions/*.appex`,
  loaded once at launch. Niche panes and panes that need specific hardware or
  accounts are excluded.
- Snippets from the snippets folder. See [snippets.md](snippets.md).
- Every palette open rescans the install roots in the background, so an app
  installed while Heycast runs appears on the next open. Opens that arrive
  during a scan collapse into one follow-up scan.
- Icons are cached per bundle, so a rescan does not re-render the list.

## Ranking

- Applications use name tiers, best first: exact, prefix, acronym,
  word-prefix, substring, subsequence. Usage breaks ties inside a tier.
- Snippets use the same tiers against their keyword and name; the better
  match counts. The exact keyword (case-sensitive) always ranks first.
- Settings panes use the same tiers against their name and their name without
  hyphens, so `wifi` and `wi-fi` both find "Wi‑Fi" and `wifi` is an exact
  match. They appear only in the all scope and never on an empty query.
  Usage only applies to apps, so an app with history outranks a pane in the
  same tier.
- Invalid snippet files appear after the results in the snippets scope, with
  the validation reason, and `⌘↩` reveals them in Finder.
- Empty query: frequently and recently launched apps first, then the rest
  alphabetically, then snippets by keyword, then invalid files by filename,
  then built-in commands by name.
- The panel keeps a fixed height of seven rows and scrolls beyond that.

## Commands

Built-in commands are ordinary rows in the all scope. Type their name; there is
no prefix, `>` grammar or separate mode.

| Command            | Does                                                                       |
| ------------------ | -------------------------------------------------------------------------- |
| `Sleep`            | Sleeps the Mac (runs `/usr/bin/pmset sleepnow`)                            |
| `Open Permissions` | Opens the window on the Permissions tab                                    |
| `Open Config`      | Opens `config.json` in the default editor                                  |
| `Open Settings`    | Opens the window on the General tab, also when the menu-bar icon is hidden |
| `Quit Heycast`     | Quits the app                                                              |

- Commands are matched by name with the same tiers as applications.
- They do not appear in the snippets scope and have no global shortcut.
- **Lock Screen is not offered.** macOS 26 removed `CGSession`, and the
  remaining mechanisms need either a private API or an Automation grant, which
  would break the no-new-permission rule.
- Window actions stay on their hotkeys and in the Window menu; they are not
  duplicated as palette rows.

## Row actions

| Keys  | Action                                            |
| ----- | ------------------------------------------------- |
| `⌘↩`  | Reveal the selected app or snippet file in Finder |
| `⌥⌘C` | Copy its path                                     |
| `⌥⌘B` | Copy an app's bundle identifier, when it has one  |

The footer lists only the actions that work for the selected row. System
Settings pane rows have no file to reveal or copy and no bundle-identifier
action, so `↩` opens the pane and the footer shows only `↩ open   esc`.

## Usage history

- Stored locally in
  `~/Library/Application Support/net.nilambar.heycast/usage.json`.
- Scores damp raw launch counts logarithmically and halve every 30 days without
  a launch.
- Capped at the 200 most recently used apps.
