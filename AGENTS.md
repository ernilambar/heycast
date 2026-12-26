# AGENTS.md

## Overview

`heycast` is a macOS menu-bar launcher: one shortcut opens apps, pastes
snippets and snaps windows. Native accessory app (`LSUIElement`), local files
only. Swift 6, SwiftUI, AppKit, Carbon hotkeys, ServiceManagement; Swift
Testing for the suite.

## Setup

- macOS 15+, Apple silicon only.
- Swift 6 toolchain; Command Line Tools suffice. No package dependencies.
- Run `make dev-cert` once so TCC grants survive rebuilds. The release
  identity ("Heycast", `make release-cert`) lives only on CI and release
  machines.

## Commands

| Command | Effect |
|---|---|
| `make run` | debug build, install `/Applications/Heycast Dev.app`, quit **every** running copy, launch |
| `make test` | full suite; `make test FILTER=KeymapTests` runs one |
| `make bundle` | release build, arm64 check, bundle + zip under `dist/` (overwrites it); dev identity, else ad-hoc with a warning |
| `make bundle-release` | same, release signing gate; requires "Heycast", never falls back |
| `make stop` | quit a running instance |
| `make dev-cert` / `make release-cert` | one-time signing identities |
| `make reset-permissions` | **destructive**; see [Safety](#safety) |
| `make clean` | remove `.build/` and `dist/` |

Local bundles are `Heycast Dev` (`net.nilambar.heycast.dev`), not
`Heycast.app`.

## Non-negotiables

- **No network calls at runtime.** No telemetry, analytics, crash reporting
  or remote config (`docs/positioning.md`). Dev tooling is exempt.
- **No third-party dependencies.** System frameworks only.
- **Accessibility is the only permission**, requested lazily at first snippet
  or window use, never at launch.
- **Config applies immediately.** `SettingsModel` writes `config.json`
  atomically; the app re-registers in place. No relaunch.
- **Shortcut actions are flat dotted strings** (`window.left`), declared as
  `KeymapAction` cases. New commands get `defaultShortcut: nil`; never claim a
  combination in `SystemShortcuts`. `""` in `keymaps` disables an action.
- **`Resources/Info.plist` owns the version**: bump
  `CFBundleShortVersionString` and `CFBundleVersion`, nothing else. Tag
  `vX.Y.Z` must match and `CHANGELOG.md` must validate for it
  (`CONTRIBUTING.md` § Releasing).
- **One build path:** `scripts/dev.sh` and `scripts/bundle.sh` own bundling
  and signing; `Makefile` stays a thin wrapper.
- **Releases are never ad-hoc signed.** The designated requirement must equal
  `Resources/release-identity.txt`; a mismatch revokes every user's
  Accessibility grant. Never commit `*.p12`, `*.pem` or keychain files.
- **Never hand-edit generated files.** `AppIcon.icns` comes from
  `AppIcon.svg` via `./scripts/icon.sh`. `dist/`, `.build/` and signing
  material stay untracked.
- **4-space indentation** in Swift and shell. One concern per
  `Sources/Heycast/*.swift` file; see [Where things live](#where-things-live).

## Where things live

| Path | Ownership |
|---|---|
| `HeycastApp.swift`, `AppDelegate.swift` | entry point, status bar, panel lifecycle, action dispatch |
| `AppConfig.swift`, `Keymap.swift` | `config.json`, paths, keymap actions and defaults |
| `HotKey.swift`, `HotKeyController.swift` | shortcut parsing, Carbon registration |
| `Palette*.swift` | palette panel, results, ranking |
| `SettingsCatalog.swift` | System Settings pane catalog, filter and names |
| `Snippet*.swift` | front matter, placeholders, typed expansion, scripts, paste |
| `WindowManager.swift`, `WindowAction.swift` | window snapping and undo |
| `SettingsModel.swift`, `Permission*.swift` | settings writes, TCC status, Permissions tab |
| `SupportDirectory.swift` | the single Application Support folder |
| `Tests/HeycastTests/` | pure-logic suites only |

`config.json` keys: `keymaps` (flat action → shortcut) and optional
`snippetsDirectory`.

## Recipes

- **New shortcut command:** `KeymapAction` case with `defaultShortcut: nil`
  (+ `menuTitle` if in the menu), handle it in
  `AppDelegate.perform(_:toggling:)`, update `docs/keymaps.md` and
  `CHANGELOG.md`.
- **User-facing change:** update its reference — shortcuts
  `docs/keymaps.md`, snippets `docs/snippets.md`, ranking `docs/search.md`,
  install/usage `README.md`, positioning `docs/positioning.md` (reuse
  verbatim). Architecture, build and signing go to `CONTRIBUTING.md`.
- **Config-format change:** dev and release share
  `~/Library/Application Support/net.nilambar.heycast/`. Back it up first:
  `cp -R "$HOME/Library/Application Support/net.nilambar.heycast" ~/heycast-backup`.
- **Changelog:** `npx --yes @nilambar/flatlog@3 bullet "Added: ..."`
  (`Added:`, `Changed:`, `Fixed:`). Releases use `... release <version>`,
  `... validate <version>`, then `... next`.

## Quality Gate

Before declaring a task complete, each must exit 0, in order:

1. `make test`
2. `npx --yes @nilambar/flatlog@3 validate`
3. `make bundle`

`make bundle-release` is the CI release gate; it fails without the release
identity, so do not expect it to pass locally.

For UI or behavior changes, also `make run` and exercise the changed path:
`⌥Space` palette, `⌥⇧Space` snippets, menu-bar right-click, Settings and the
Permissions tab. Panel, event tap, hotkey and TCC code have no unit tests.

## Safety

- `make reset-permissions` runs `tccutil reset All` for the release
  identifier as well as `.dev`. Never run it unless asked. Dev-only cleanup:
  `tccutil reset All net.nilambar.heycast.dev` and
  `defaults delete net.nilambar.heycast.dev`.
- Confirm before `make run` (writes `/Applications`, quits every copy) or
  `make bundle` (overwrites `dist/`) when the user may be using the app.
- Untrusted branches: `make` runs that branch's `scripts/` with the login
  keychain unlocked. Review `scripts/`, `Makefile` and `Package.swift` first
  (`CONTRIBUTING.md` § Testing a pull request).

## Maintenance

Update this file when a command, release step, doc reference or test category
changes. Keep project-wide rules here; link to `CONTRIBUTING.md` for detail.
