# AGENTS.md

## Overview

macOS menu-bar launcher: apps, System Settings panes, snippets, window snapping. Swift 6, SwiftUI and AppKit, local files only. Accessory app (`LSUIElement`): no Dock icon, one status-bar item. The palette is a borderless `nonactivatingPanel` that takes keyboard focus without activating the app.

## Setup

- macOS 15+, Apple silicon; Swift 6 toolchain (Command Line Tools suffice); Node.js 22+ for the `npx` checks.
- `make dev-cert` once so TCC grants survive rebuilds. Release identity ("Heycast", `make release-cert`) lives only on CI/release machines.

## Commands

| Command                               | Effect                                                                                            |
| ------------------------------------- | ------------------------------------------------------------------------------------------------- |
| `make run`                            | debug build, install `/Applications/Heycast Dev.app`, quit all copies, launch                     |
| `make test`                           | full suite; `make test FILTER=KeymapTests` runs one                                               |
| `make bundle`                         | release build + arm64 check + zip to `dist/` (overwrites); dev identity, else ad-hoc with warning |
| `make bundle-release`                 | same, requires "Heycast", never falls back                                                        |
| `make stop`                           | quit running instance                                                                             |
| `make dev-cert` / `make release-cert` | one-time signing identities                                                                       |
| `make reset-permissions`              | destructive; see [Safety](#safety)                                                                |
| `make clean`                          | clean Swift build products, remove `dist/`                                                        |
| `npx prettier@3 --write "**/*.md"`    | format Markdown after edits                                                                       |

Dev bundle: `Heycast Dev` (`net.nilambar.heycast.dev`), not `Heycast.app`; `./scripts/dev.sh --release` installs a release build the same way.

## Non-negotiables

- **No runtime network calls** (telemetry, analytics, crash reporting, remote config). Dev tooling exempt.
- **No third-party dependencies.**
- **Accessibility is the only permission**, requested lazily on first snippet or window use, never at launch.
- **Config applies immediately:** `SettingsModel` writes `config.json` atomically, re-registers in place.
- **Shortcuts are flat dotted strings** (`window.left`) as `KeymapAction` cases. New ones use `defaultShortcut: nil`; never claim a combination in `SystemShortcuts`; `""` disables.
- **Version lives in `Resources/Info.plist`** (`CFBundleShortVersionString`, `CFBundleVersion`). Tag `vX.Y.Z` must match; `CHANGELOG.md` must validate.
- **One build path:** `scripts/dev.sh` and `scripts/bundle.sh` own bundling and signing; `Makefile` is a thin wrapper.
- **Releases are never ad-hoc signed.** Requirement must equal `Resources/release-identity.txt`; a mismatch revokes every user's Accessibility grant. Never commit `*.p12`, `*.pem` or keychain files.
- **Never hand-edit generated files** (`AppIcon.icns` from `AppIcon.svg` via `./scripts/icon.sh`); `dist/`, `.build/` and signing material stay untracked.
- **4-space indentation**; one concern per `Sources/Heycast/*.swift`.

## Where things live

| Path                                                                                               | Ownership                                                         |
| -------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------- |
| `HeycastApp.swift`, `AppDelegate.swift`                                                            | entry point, status bar, panel lifecycle, action dispatch         |
| `AppConfig.swift`, `Keymap.swift`                                                                  | `config.json`, keymap actions and defaults                        |
| `HotKey*.swift`, `SystemShortcuts.swift`                                                           | shortcut parsing, Carbon registration, combinations macOS owns    |
| `Palette*.swift`, `ApplicationCatalog.swift`, `UsageStore.swift`                                   | palette panel, app index, ranking, usage history                  |
| `SettingsCatalog.swift`                                                                            | System Settings pane catalog                                      |
| `Snippet*.swift`, `Clipboard.swift`, `SyntheticKeyboard.swift`                                     | front matter, placeholders, expansion, scripts, paste             |
| `WindowManager.swift`, `WindowAction.swift`                                                        | window snapping and undo                                          |
| `Main*.swift`, `SettingsModel.swift`, `SettingsView.swift`, `Permission*.swift`, `AboutView.swift` | tabbed window, settings writes, TCC status                        |
| `SupportDirectory.swift`                                                                           | Application Support folder                                        |
| `Tests/HeycastTests/`                                                                              | pure-logic suites only, via `@testable import`                    |
| `Resources/`                                                                                       | `Info.plist`, `release-identity.txt`, app icon                    |
| `scripts/`                                                                                         | build, bundle, signing and icon scripts                           |
| `.github/workflows/`                                                                               | `ci.yml` (tests, manual signing job), `release.yml` (tag release) |
| `docs/`                                                                                            | user references: keymaps, palette, snippets                       |

`config.json`: `keymaps` (action → shortcut), optional `snippetsDirectory`, optional `showMenuBarIcon` (written only when `false`). `AppConfig.resolvedKeymap()` validates bindings; `AppDelegate.applyConfig()` runs on every file change and re-registers hotkeys only when the keymap differs.

## Recipes

- **New shortcut:** `KeymapAction` case (`defaultShortcut: nil`, `menuTitle` if in menu) → `AppDelegate.perform(_:toggling:)` → `docs/keymaps.md`, `CHANGELOG.md`.
- **User-facing change:** update its reference (`docs/keymaps.md`, `docs/snippets.md`, `docs/palette.md`, `README.md`). Snippet format or behavior: also `docs/snippets-agents.md`, the guide for agents writing snippets. Architecture and build: this file. Signing and releasing: `CONTRIBUTING.md`.
- **Config format:** back up first: `cp -R "$HOME/Library/Application Support/net.nilambar.heycast" ~/heycast-backup`.
- **Changelog:** `npx --yes @nilambar/flatlog@3.4.0 bullet "Added: ..."` (`Added:`, `Changed:`, `Fixed:`). Releases: `npx --yes @nilambar/flatlog@3.4.0 release <version>`, `... validate <version>`, then `... next`.

## Gotchas

- TCC prompts appear only for a bundled app in `/Applications`, not `swift run`.
- TCC keys grants to the signature: ad-hoc builds lose Accessibility on every rebuild. After an identity change the old grant still shows ON but no longer applies; reset it and grant again.
- Builds not signed as "Heycast" get the `.dev` identifier, so grants never collide, but `SupportDirectory` is fixed: **dev and release share config, snippets and usage**.
- `HEYCAST_SIGN_IDENTITY` overrides the local signing identity; release builds reject anything but "Heycast".
- Hotkeys need no grant; the event tap needs no Input Monitoring.

## Safety

- `make reset-permissions` runs `tccutil reset All` for the release identifier and `.dev`; never run it unless asked. Dev cleanup: `tccutil reset All net.nilambar.heycast.dev` and `defaults delete net.nilambar.heycast.dev`.
- Confirm before `make run` or `make bundle` when the app may be in use.
- Untrusted branches: `make` runs the branch's `scripts/` with the login keychain unlocked. Review `scripts/`, `Makefile` and `Package.swift` first.

## Maintenance

Update on command, release, doc or test changes. Keep it under 100 lines.

## Quality Gate

Run before declaring work complete. All must exit 0, in order:

1. `npx prettier@3 --check "**/*.md"`
2. `npx --yes @nilambar/flatlog@3.4.0 validate`
3. `make test`
4. `make bundle`

CI runs 2 and 3 on `macos-15` for PRs and pushes to `main`, skipping docs-only changes. `make bundle-release` is the release gate; fails locally without the release identity.

UI or behavior changes: also `make run` and exercise the changed path (palette, snippets, menu-bar menu, Settings, Permissions). Panel, event tap, hotkey and TCC code have no unit tests.
