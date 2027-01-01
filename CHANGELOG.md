# Changelog

## 0.2.11 - 2026-12-29

- Added: Show Menu Bar Icon in Settings hides or shows the menu-bar icon.
- Added: Open Settings and Quit Heycast palette commands.
- Changed: Opening Heycast while it is running shows Settings.

## 0.2.10 - 2026-12-26

- Added: Open System Settings panes from the palette.
- Changed: Applications in the palette are labelled as Application on the right.
- Fixed: Editing a snippet file in place now updates inline expansion the next time the palette opens.

## 0.2.9 - 2026-12-13

- Added: `format: html` front matter pastes snippets as rich text with a plain-text fallback.

## 0.2.8 - 2026-12-09

- Changed: The palette keeps a fixed height instead of resizing as results change.
- Changed: Edit Config seeds config.json listing every action but setting none, so defaults stay current.
- Fixed: Snippet keywords with characters typed using Option, like @ on many non-US layouts, now expand.
- Fixed: A snippet or window command run while Heycast's window is in front no longer goes to an earlier app.
- Fixed: Settings no longer shows a snippets folder under a similarly named home folder as another user's path.

## 0.2.7 - 2026-12-07

- Changed: Settings, Permissions and About share one tabbed window; the Permissions tab replaces the setup wizard.

## 0.2.6 - 2026-11-24

- Changed: macOS 15 or later is now required.
- Fixed: Settings no longer flags shortcuts disabled or rebound in macOS System Settings.

## 0.2.5 - 2026-11-24

- Added: A brief on-screen message explains a failed app launch, snippet script, paste or window command.
- Changed: Both left and right clicks on the menu-bar item open the menu.
- Changed: Settings explains invalid, duplicate and unknown shortcuts in config.json and refuses to record duplicates.
- Fixed: Settings no longer overwrites an invalid config.json, and a broken hand edit keeps the running shortcuts.
- Fixed: Typed keywords no longer match across app switches or clicks, and a slow script never pastes into another app.
- Fixed: A slow or hanging shell profile no longer stops script snippets from running.
- Fixed: Launch at Login stays on while awaiting approval and updates after returning from System Settings.

## 0.2.4 - 2026-11-21

- Changed: Launch at Login is toggled only in Settings, not in the permission wizard summary.

## 0.2.3 - 2026-11-08

- Added: Use Default in Settings clears a custom snippets folder and returns to the default.
- Changed: Launch at Login is toggled only in the Settings window, not the menu-bar menu.
- Changed: Edit Config and Reveal moved into the Settings footer, dropping the full-width Config section.
- Changed: The Settings snippets hint is now a link to the snippet format docs on GitHub.

## 0.2.2 - 2026-11-06

- Fixed: Palette snippet search matches by keyword or name instead of only the exact keyword.

## 0.2.1 - 2026-11-06

- Changed: Local builds install as Heycast Dev, so they no longer reset the release Accessibility grant.

## 0.2.0 - 2026-11-06

- Added: Launch at Login through SMAppService, with a menu toggle, settings toggle and setup summary.
- Added: Settings window for shortcuts, snippets folder and Launch at Login; changes apply immediately.
- Added: Horizontal thirds and one-step Undo Window Move in the Window submenu.
- Added: Palette row actions: ⌘↩ reveal, ⌥⌘C copy path, ⌥⌘B copy bundle identifier.
- Added: Built-in palette commands: Sleep, Open Permissions and Open Config.
- Added: Text-snippet placeholders: {date}, {time}, {clipboard} and {uuid}, with escaped literal braces.
- Changed: Palette default is ⌥Space, snippets ⌥⇧Space; ⌘Space and ⌃Space stay with macOS.
- Changed: Accessibility is requested at first snippet or window use, not at launch.
- Changed: Releases use a stable signing identity and a fixed designated requirement, so updates keep Accessibility.
- Fixed: Snippet pastes restore the previous clipboard after the paste; a newer copy wins.

## 0.1.0 - 2026-11-05

- Added: Menu-bar palette for apps in /Applications, /System/Applications and ~/Applications, ranked by usage.
- Added: Snippet expansion and pasting from Markdown front matter, including script snippets.
- Added: Window management for halves, maximize and center.
- Added: Configurable global shortcuts in config.json, with an Edit Config menu item.
- Added: Accessibility setup wizard, reopenable from the menu.
- Added: About panel with the app version and project links.
- Added: Unit tests for the pure logic and CI on macos-15.
- Changed: Apple silicon only, macOS 14 or later; no Intel build.
- Changed: Not notarized; the Homebrew cask clears quarantine and a manual unzip is blocked.
- Changed: No login item or in-app updater; update with brew upgrade --cask heycast.
- Changed: Configuration changes apply on the next launch.
- Changed: No telemetry of any kind and no crash reporting.
