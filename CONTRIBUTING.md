# Contributing to heycast

Developer notes: build, test, layout, CI and the system-level details that only
matter while developing. For what the app does, see [README.md](README.md); for
the one-sentence positioning and the scope it rules out, see
[docs/positioning.md](docs/positioning.md).

## Requirements

- macOS 15+
- Swift 6 toolchain (Command Line Tools are enough; Xcode is not required)

## Build & run

```sh
make run               # debug build, install to /Applications, launch
make test              # unit tests (Swift Testing)
make bundle            # release .app, -macos-arm64.zip and SHA256SUMS under dist/
make bundle-release    # the same bundle, signing with the release identity only
make stop              # quit a running instance
make reset-permissions # clear TCC answers
make dev-cert          # one-time: stable signing identity so grants survive rebuilds
make release-cert      # one-time: the "Heycast" identity that signs every release
make clean
```

Both scripts build only `darwin/arm64` and refuse to run on other hosts.

`./scripts/dev.sh --release` installs a release build the same way.

The app is an accessory (`LSUIElement`) app: no Dock icon, one status-bar item.
Its icon is the H monogram drawn as a template image (`StatusBarIcon.swift`), so
the system tints it black or white for the current menu-bar appearance instead
of showing the colored app icon.
SwiftUI content is hosted in a borderless floating `NSPanel` that toggles from
the status-bar item, the palette hotkey (`⌥Space`), the snippets-only hotkey
(`⌥⇧Space`) or the menu-bar menu.

## Panel

The panel is transparent and borderless, 620 points wide and 157–385 points
tall depending on the result count, centered on the screen under the pointer
with its top edge offset 20% from the top. It is `nonactivatingPanel` +
`canBecomeKey`, so it can take keyboard focus from the launcher.

## Keymaps

Global shortcuts are declared by `KeymapAction` in `Keymap.swift`, which owns
the action name used in `config.json`, its optional default shortcut and its
menu title. `AppConfig.resolvedKeymap()` resolves configured bindings, rejects
invalid and duplicate combinations, and yields the `Keymap` that
`AppDelegate` registers through one `HotKeyController` per action.
`AppDelegate.applyConfig()` repeats that resolution whenever `config.json`
changes (the settings tabs write it atomically, and a directory watcher
catches hand edits), re-registering only when the keymap actually differs.
`SystemShortcuts` lists the combinations macOS owns; the Shortcuts tab shows
those conflicts and any `RegisterEventHotKey` failure with a Change action.

To add a command (window management, for example): add a `KeymapAction` case,
give it a `defaultShortcut` or leave it `nil` to require an explicit bind, set
a `menuTitle` if it belongs in the status-bar menu, and handle it in
`AppDelegate.perform(_:toggling:)`. The config shape does not change.

Action names stay flat strings. Group related commands with a dot namespace
rather than nesting objects, so resolution remains a single
`[String: String]` pass:

```json
{
  "keymaps": {
    "palette": "alt+space",
    "snippets": "alt+shift+space",
    "window.left": "ctrl+alt+left",
    "window.right": "ctrl+alt+right",
    "window.top": "ctrl+alt+up",
    "window.bottom": "ctrl+alt+down",
    "window.maximize": "ctrl+alt+return",
    "window.center": "ctrl+alt+c"
  }
}
```

Give new commands `defaultShortcut: nil` until their defaults are safe to
claim globally; an unbound action stays disabled and does not register a
hotkey.

## Permissions while developing

The app needs one grant today: **Accessibility**, used for inline snippet
expansion and for typing ⌘V into the app in front after the palette copies a
snippet body.

The main window does not open at launch. The Permissions tab shows the grant's
status and is selected the first time a snippet or window command is blocked
without Accessibility, and from "Permissions…" in the menu-bar item. Statuses
refresh when the app becomes active, because grants are changed in System
Settings. There is no setup-complete flag; the Permissions tab is the single
setup surface.

- The global hotkeys need no grant: Carbon `RegisterEventHotKey` is delivered
  by the window server.
- Microphone and Speech Recognition are not asked for because no audio exists.
  Add them with the voice feature — and Speech only if transcription uses
  Apple's `SFSpeechRecognizer` rather than a remote model.
- Input Monitoring is not needed: typed-keyword expansion uses a keyboard
  event tap that can modify events, which Accessibility authorizes. Only a
  listen-only tap would need Input Monitoring.
- Screen Recording and Full Disk Access are not asked for; nothing reads the
  screen or protected files such as Mail, Messages and Safari.
- System prompts only appear for a bundled, `/Applications`-installed app;
  `swift run` does not get them.
- Ad-hoc signatures change on every build, and macOS keys TCC entries to the
  signature, so rebuilds re-prompt. Run `make dev-cert` once: it creates a
  self-signed "Heycast Dev" identity that the scripts use automatically, so
  grants survive `make run`. `HEYCAST_SIGN_IDENTITY` overrides the identity.
  The dev identity is for local builds only; releases use "Heycast" (see
  [Release signing](#release-signing)).
  After creating it (or switching identity), run `make reset-permissions` and
  grant again: an existing grant still points at the old signature, so it
  shows ON in System Settings but does not apply.
- Any build not signed with the release identity ships as `Heycast Dev`,
  identifier `net.nilambar.heycast.dev`, installed to
  `/Applications/Heycast Dev.app`. TCC keeps one entry per identifier, so a
  dev build and a release sharing one identifier would overwrite each other's
  grant. Files are shared: `SupportDirectory` hardcodes
  `net.nilambar.heycast/`, so both variants read the same config, snippets
  and usage. Back that folder up before testing a config-format change.
  `make run` quits every running copy first, because
  only one process can hold the global shortcuts.
- Screen Recording and Full Disk Access only take effect after relaunching.
  macOS offers "Quit & Reopen" for screen recording; full disk access is
  granted by adding the app with `+` in the pane.
- `make reset-permissions` runs `tccutil reset All <bundle id>` for the
  release and `.dev` identifiers.

## Testing a pull request

A PR builds as `Heycast Dev` (see above), so testing it never touches the
installed release or its Accessibility grant.

**Read the PR's `scripts/`, `Makefile` and `Package.swift` changes before
running anything.** `make` runs the PR's shell scripts with your login keychain
unlocked, and codesign can use the `Heycast` release key there without a
prompt. A malicious script could sign any binary as the release, and that
binary would inherit Accessibility on every user's Mac. Test untrusted PRs on
a machine or user account without the release identity.

```sh
gh pr checkout 42      # fetch the PR branch and switch to it
make test              # pure-logic suite
make run               # quits every running copy, installs and launches Heycast Dev
```

Then exercise what the PR changes in the running app. Accessibility granted to
`Heycast Dev` once carries over to every PR, as long as `make dev-cert`'s
identity stays the same. If a snippet or window action does nothing, the grant
is stale: `make reset-permissions`, then grant `Heycast Dev` again.

Heycast Dev shares config, snippets and usage with the release, so a PR that
changes the `config.json` format writes to your real file. Copy the folder
before testing one:

```sh
cp -R "$HOME/Library/Application Support/net.nilambar.heycast" ~/heycast-backup
```

When done, follow [Back to the Homebrew release](#back-to-the-homebrew-release).

To check the full release gate the PR will face in CI, run the
[Quality Gate](AGENTS.md#quality-gate) steps too: `make test`,
`npx @nilambar/flatlog@3 validate` and `make bundle`. A user-facing PR without a
`CHANGELOG.md` bullet is incomplete.

## Back to the Homebrew release

When you stop working on the repo, remove the dev app and run the cask build
alone. The release keeps its Accessibility grant, and config, snippets and
usage stay put because both builds share them.

1. In Heycast Dev, turn off **Launch at Login** if you turned it on. A deleted
   app can leave a stale login item behind.
2. Quit every copy and delete the dev app:

   ```sh
   make stop
   rm -rf "/Applications/Heycast Dev.app"
   ```

3. Forget the dev app's grant and preferences:

   ```sh
   tccutil reset All net.nilambar.heycast.dev
   defaults delete net.nilambar.heycast.dev
   ```

   Do not use `make reset-permissions` here: it also resets the release's
   grant.
4. Put the cask build back, in case `./scripts/dev.sh --release` with the
   release identity replaced `/Applications/Heycast.app`, then launch it:

   ```sh
   brew reinstall --cask heycast
   open /Applications/Heycast.app
   ```

   The cask build has the same signature as the one you granted, so it keeps
   Accessibility. If it does not, run
   `tccutil reset Accessibility net.nilambar.heycast` and grant it once more.
5. If a dev build changed `config.json`, restore the backup from
   [Testing a pull request](#testing-a-pull-request):

   ```sh
   cp ~/heycast-backup/config.json "$HOME/Library/Application Support/net.nilambar.heycast/"
   ```

Coming back to the repo later needs no setup: `make run` reinstalls Heycast
Dev, which asks for Accessibility once.

## Icon

`Resources/AppIcon.svg` is the 1024x1024 source and `Resources/AppIcon.icns` is
generated from it and committed, so a build needs no renderer.
`CFBundleIconFile` in the plist names it and `assemble_bundle` copies it into
`Contents/Resources`. After editing the SVG, run `./scripts/icon.sh` (
`sips` rasterizes the SVG, `iconutil` packs every size) and rebuild.

## Release signing

Two identities exist, and they never mix:

| Identity | Used by | Created by |
| --- | --- | --- |
| `Heycast Dev` | `make run`, `make bundle` on a developer machine | `make dev-cert` |
| `Heycast` | every published build, CI only | `make release-cert` |

`Heycast` is a self-signed certificate with a ten-year validity and the
code-signing EKU. macOS keys Privacy & Security grants to the signature, so
this one certificate is the TCC key for every installed copy: rotating it
changes the designated requirement and silently resets Accessibility for all
users at the next `brew upgrade`. Keep one identity for the life of the 0.x
line.

### The designated requirement

`Resources/release-identity.txt` is the requirement the identity produces:

```text
identifier "net.nilambar.heycast" and certificate leaf = H"…"
```

It is committed, and `scripts/bundle.sh --release` fails when a build's
requirement differs from it. That is deliberately a build failure, not a
warning: a mismatch means the certificate was recreated, and shipping it
would revoke every existing grant. Only rewrite the file with
`./scripts/release-cert.sh --record` when the rotation is intentional, and
say so in the release notes so users know to grant Accessibility again.

### Creating the identity (once)

```sh
make release-cert     # creates "Heycast", exports .p12, records the requirement
```

The .p12, its password and a CI keychain password (`keychain-password.txt`) go
to `~/.heycast/release/` (`chmod 600`), never into
the repository; `.gitignore` blocks `*.p12`, `*.pem` and `*.keychain*` anyway.

**Back that folder up somewhere that outlives this Mac** — a password manager,
an encrypted disk, or both. If the keychain is wiped and the backup is gone,
the certificate has to be recreated, and the next release resets Accessibility
for everyone.

Then store the three secrets on the `release` environment of the GitHub
repository (it has a required reviewer, so publishing waits for a human):

```sh
base64 -i ~/.heycast/release/heycast.p12 | gh secret set HEYCAST_P12 --env release
gh secret set HEYCAST_P12_PASSWORD --env release < ~/.heycast/release/password.txt
gh secret set KEYCHAIN_PASSWORD --env release < ~/.heycast/release/keychain-password.txt
```

To sign on a second machine, import the backup instead of recreating it:

```sh
security import ~/.heycast/release/heycast.p12 -k login.keychain-db \
  -P "$(cat ~/.heycast/release/password.txt)" -T /usr/bin/codesign
```

### Checking a build

```sh
make bundle-release
codesign -d -r- dist/Heycast.app    # must equal Resources/release-identity.txt
codesign -dv dist/Heycast.app       # must say Authority=Heycast
```

The manual **signing** job in `.github/workflows/ci.yml` does the same thing in
CI and builds twice to prove the requirement reproduces. Run it from the
Actions tab (`workflow_dispatch`) before a tag, or after touching anything that
signs.

`spctl` rejects the app by design because it is not notarized. Do not gate on
it; the cask clears the quarantine flag instead.

## Releasing

Cadence is per phase, not per calendar: a release ships when a phase in the
plan is done and has met its acceptance criteria. Versions follow semantic
versioning, stay `0.x` through the planned phases, and each tag needs a
validated `CHANGELOG.md` entry. There is no beta channel and no in-app updater.

`CHANGELOG.md` uses [flatlog](https://github.com/ernilambar/flatlog): flat
bullets prefixed `Added:`, `Changed:` or `Fixed:`, newest release first, with
an optional topmost `## X.X.X - YYYY-MM-DD` placeholder for work in progress.
Run `npx @nilambar/flatlog@3 validate` before committing changelog edits.

`Resources/Info.plist` owns the version: `CFBundleShortVersionString` is the
release version and `CFBundleVersion` its build number. Nothing else stores it,
so a bump is a single-file change.

1. Bump both keys in `Resources/Info.plist`.
2. Promote the unreleased block with
   `npx @nilambar/flatlog@3 release X.Y.Z` (skip this when the version header
   already exists), then check it with `npx @nilambar/flatlog@3 validate X.Y.Z`.
3. Run `make test && make bundle` and check `dist/` by hand. To test the exact
   CI path, run the signing job from the Actions tab first.
4. Commit, then tag and push: `git tag -a vX.Y.Z -m vX.Y.Z && git push origin main vX.Y.Z`.
5. After the release, run `npx @nilambar/flatlog@3 next` to open the next
   unreleased block.

Pushing the tag runs `.github/workflows/release.yml`. It waits for approval on
the `release` environment, then rejects a tag whose version differs from the
plist, rejects a tag whose changelog does not validate for that version, runs
the tests, imports the `Heycast` identity from the environment secrets, builds
with signing enforced, checks the designated requirement, and publishes
`Heycast-macos-arm64.zip` and `SHA256SUMS` on the GitHub release. A missing or
mismatched certificate fails the job; the release path never falls back to
ad-hoc signing.

The tag carries a `v` prefix; the plist keeps the bare version. The release
title is the tag alone, e.g. `v0.1.0`, and the body is `CFBundleName` plus the
tag, linking to `CHANGELOG.md` for the details.

## Layout

```
Sources/Heycast/
  HeycastApp.swift       @main entry, accessory activation policy
  AppDelegate.swift      status-bar item, config menu, panel lifecycle
  MainWindowController.swift  one window, tab selection, shared models
  MainView.swift         tab bar and tab content
  SupportDirectory.swift Application Support namespace, file locations
  AppConfig.swift        config.json loading, keymap resolution, snippets path
  Keymap.swift           keymap actions, defaults, resolved shortcut map
  HotKey.swift           hotkey parsing, display, serialization and menu key equivalent
  SystemShortcuts.swift  shortcuts macOS already owns, checked by the Shortcuts tab
  StatusBarIcon.swift    template H mark for the menu-bar item
  PaletteController.swift NSPanel configuration, placement, resize, row actions, commands
  PaletteView.swift      SwiftUI palette content, scope, results list + model
  ApplicationCatalog.swift  installed app scan and match ranking
  Snippet.swift          snippet front matter, scan/validation, placeholders
  SnippetExpander.swift  typed-keyword matching and expansion event tap
  SnippetRunner.swift    script snippets: ownership check, timeout, login-shell PATH
  SyntheticKeyboard.swift synthesized backspaces and ⌘V for snippets
  PaletteSearch.swift    merged app, snippet and command ranking; palette items
  UsageStore.swift       persisted launch counts and recency, usage scoring
  HotKeyController.swift global hotkeys via Carbon RegisterEventHotKey
  LoginItem.swift        Launch at Login through SMAppService
  WindowAction.swift     window layouts and target-screen choice
  WindowManager.swift    AX coordinate flips, window moves, one-step undo
  SettingsModel.swift    settings rows, hotkey recorder, atomic config writes
  SettingsView.swift     General, Shortcuts and Snippets panes + config footer
  Clipboard.swift        pasteboard snapshot restored after a snippet paste; snippet text/HTML writer
  Toast.swift            transient failure message that never takes focus
  Permission.swift       TCC permissions: status checks, requests, actions
  PermissionsModel.swift permission statuses and consent requests
  PermissionsView.swift  inline permission rows and move warning
  AboutView.swift        About pane and version formatting
Resources/Info.plist     LSUIElement, bundle metadata, version
Resources/release-identity.txt  designated requirement every release must match
Resources/AppIcon.svg    app icon source, 1024x1024
Resources/AppIcon.icns   generated icon bundled as Contents/Resources/AppIcon.icns
scripts/icon.sh          regenerate AppIcon.icns from AppIcon.svg
scripts/lib.sh           plist metadata, signing identity, bundle assembly, shared by the scripts
scripts/dev.sh           debug/release build, install to /Applications, relaunch
scripts/bundle.sh        release gate, bundle, zip archive, SHA256SUMS
scripts/dev-cert.sh      create the local "Heycast Dev" signing identity
scripts/release-cert.sh  create/export the "Heycast" release identity
scripts/ci-import-identity.sh  import the release identity from CI secrets
Makefile                 thin wrappers around the scripts
Tests/HeycastTests/      Swift Testing suites for the pure logic
.github/workflows/ci.yml test workflow, macOS runner, manual signing gate
.github/workflows/release.yml  tag-triggered release, publishes the bundle
docs/positioning.md      the one-sentence positioning and what it rules out
CHANGELOG.md             release notes; the only source for them
LICENSE                  MIT
```

## Tests

`make test` runs the Swift Testing suites in `Tests/HeycastTests/`: search
ranking, snippet parsing and keyword matching, merged palette ranking, usage
scoring and persistence, config path resolution and keymap resolution, and
launch history pruning. These cover the pure logic; the panel, event tap,
hotkey registration and TCC code are not unit-tested because they need real
UI/system state.

The test target depends on the executable target and imports it with
`@testable`, so the app needs no separate library target. Swift Testing ships
with the Swift 6 Command Line Tools, but SwiftPM only injects its macro plugin
in an Xcode toolchain layout, so `make test` passes the plugin path itself
when Xcode is absent.

CI (`.github/workflows/ci.yml`) runs the flatlog changelog check and `make
test` on `macos-15` for pushes to `main` and for pull requests, but skips
changes that touch only Markdown, `docs/` or `LICENSE`: a skipped push costs
zero runner minutes. Jobs are capped with `timeout-minutes` and superseded runs
are cancelled. `.github/workflows/release.yml` runs the suite again on a
version tag and publishes the release.

Standard GitHub-hosted runners are free for public repositories, so none of
this uses the account's included compute while the repository is public. If it
goes private again, those same runs draw on the monthly allowance at the macOS
rate, and every push to `main` then costs a full runner minute — keep the
`make test` habit local.


## Next

- More result sources: windows, files, system settings and commands alongside
  applications
