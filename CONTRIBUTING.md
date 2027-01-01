# Contributing to Heycast

Developer notes. For what the app does, see [README.md](README.md).

## Requirements

- macOS 15+ on Apple silicon (the scripts build `darwin/arm64` only)
- Swift 6 toolchain (Command Line Tools suffice; Xcode is not required)

## Build & run

```sh
make run               # debug build, install to /Applications, launch
make test              # unit tests (Swift Testing)
make bundle            # release .app, -macos-arm64.zip and SHA256SUMS under dist/
make bundle-release    # the same, signed with the release identity only
make stop              # quit a running instance
make reset-permissions # clear TCC answers
make dev-cert          # one-time: stable dev signing identity
make release-cert      # one-time: the "Heycast" release identity
make clean
```

`./scripts/dev.sh --release` installs a release build the same way.

The app is an accessory (`LSUIElement`) app: no Dock icon, one template-image
status-bar item. The palette is a borderless `nonactivatingPanel` that can
become key, so it takes focus without activating the app.

## Keymaps

`KeymapAction` declares each shortcut. `AppConfig.resolvedKeymap()` validates
`config.json` bindings; `AppDelegate.applyConfig()` re-resolves on every file
change and re-registers only what differs.

To add a command: a `KeymapAction` case with `defaultShortcut: nil`, an
optional `menuTitle`, and a handler in `AppDelegate.perform(_:toggling:)`.
Names stay flat dotted strings (`window.left`).

## Permissions while developing

The only grant is **Accessibility**: inline snippet expansion and the ⌘V sent
after the palette copies a snippet.

The Permissions tab opens the first time a command is blocked, or from the
menu. Hotkeys need no grant; the event tap needs no Input Monitoring.

- Prompts only appear for a bundled app in `/Applications`, not `swift run`.
- TCC keys grants to the signature; ad-hoc builds re-prompt every time. Run
  `make dev-cert` once for a stable "Heycast Dev" identity
  (`HEYCAST_SIGN_IDENTITY` overrides it), then `make reset-permissions` and
  grant again — the old grant still shows ON but no longer applies.
- Builds not signed with the release identity ship as `Heycast Dev`
  (`net.nilambar.heycast.dev`, `/Applications/Heycast Dev.app`), so dev and
  release grants never collide. Files do not get the same separation:
  `SupportDirectory` hardcodes `net.nilambar.heycast/`, so both share config,
  snippets and usage.
- `make reset-permissions` resets both the release and `.dev` identifiers.

## Testing a pull request

**Read the PR's `scripts/`, `Makefile` and `Package.swift` changes first.**
`make` runs them with your login keychain unlocked, and codesign can use the
`Heycast` release key without a prompt: a malicious script could sign any
binary as the release. Test untrusted PRs on a machine or account without the
release identity.

```sh
cp -R "$HOME/Library/Application Support/net.nilambar.heycast" ~/heycast-backup
gh pr checkout 42
make test
make run               # installs and launches Heycast Dev
```

The backup matters when the PR changes the `config.json` format, since Heycast
Dev writes your real file. The `Heycast Dev` Accessibility grant carries over
across PRs while the dev identity is unchanged; if snippets or window actions
do nothing, `make reset-permissions` and grant again.

The CI gate is the [Quality Gate](AGENTS.md#quality-gate): `make test`,
`npx @nilambar/flatlog@3.4.0 validate`, `make bundle`. A user-facing PR needs a
`CHANGELOG.md` bullet.

## Back to the Homebrew release

1. In Heycast Dev, turn off **Launch at Login** (a deleted app can leave a
   stale login item).
2. Remove the dev app and its grant — not `make reset-permissions`, which also
   resets the release:

   ```sh
   make stop
   rm -rf "/Applications/Heycast Dev.app"
   tccutil reset All net.nilambar.heycast.dev
   defaults delete net.nilambar.heycast.dev
   ```

3. Restore the cask build (in case `./scripts/dev.sh --release` replaced it):

   ```sh
   brew reinstall --cask heycast
   open /Applications/Heycast.app
   ```

   It keeps Accessibility; if not,
   `tccutil reset Accessibility net.nilambar.heycast` and grant once more.

4. If a dev build changed `config.json`, restore it:

   ```sh
   cp ~/heycast-backup/config.json "$HOME/Library/Application Support/net.nilambar.heycast/"
   ```

## Icon

Edit `Resources/AppIcon.svg`, then run `./scripts/icon.sh` to regenerate the
committed `AppIcon.icns`.

## Release signing

| Identity      | Used by                           | Created by          |
| ------------- | --------------------------------- | ------------------- |
| `Heycast Dev` | `make run`, `make bundle` locally | `make dev-cert`     |
| `Heycast`     | every published build, CI only    | `make release-cert` |

`Heycast` is a self-signed, ten-year code-signing certificate. It is the TCC
key for every installed copy: rotating it silently resets Accessibility for all
users at the next `brew upgrade`. Keep one identity for the whole 0.x line.

### The designated requirement

`Resources/release-identity.txt` holds the requirement the identity produces:

```text
identifier "net.nilambar.heycast" and certificate leaf = H"…"
```

`scripts/bundle.sh --release` fails when a build differs from it — a mismatch
means the certificate was recreated. Rewrite it with
`./scripts/release-cert.sh --record` only for an intentional rotation, and say
so in the release notes.

### Creating the identity (once)

```sh
make release-cert     # creates "Heycast", exports .p12, records the requirement
```

The .p12, its password and `keychain-password.txt` go to `~/.heycast/release/`
(`chmod 600`), never the repo (`.gitignore` blocks `*.p12`, `*.pem`,
`*.keychain*`). **Back that folder up off this Mac**; losing it forces a
rotation.

Store the secrets on the `release` environment (required reviewer):

```sh
base64 -i ~/.heycast/release/heycast.p12 | gh secret set HEYCAST_P12 --env release
gh secret set HEYCAST_P12_PASSWORD --env release < ~/.heycast/release/password.txt
gh secret set KEYCHAIN_PASSWORD --env release < ~/.heycast/release/keychain-password.txt
```

On a second machine, import instead of recreating:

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

The manual **signing** job in `ci.yml` does the same twice to prove it
reproduces; run it before a tag or after touching signing. `spctl` rejects the
app by design (not notarized).

## Releasing

One release per completed plan phase; semver, `0.x`. `CHANGELOG.md` uses
[flatlog](https://github.com/ernilambar/flatlog).

1. Bump both keys in `Resources/Info.plist`.
2. `npx @nilambar/flatlog@3.4.0 release X.Y.Z` (skip if the header exists), then
   `npx @nilambar/flatlog@3.4.0 validate X.Y.Z`.
3. `make test && make bundle`; check `dist/`. Optionally run the signing job.
4. `git tag -a vX.Y.Z -m vX.Y.Z && git push origin main vX.Y.Z`.
5. `npx @nilambar/flatlog@3.4.0 next`.

The tag runs `release.yml`: after approval it checks the version and
changelog, tests, signs with the release identity (never ad-hoc), verifies the
requirement and publishes the zip and `SHA256SUMS`.

## Layout

| Path                  | Contents                                                                                   |
| --------------------- | ------------------------------------------------------------------------------------------ |
| `Sources/Heycast/`    | the app, one concern per file, named for it (see [AGENTS.md](AGENTS.md#where-things-live)) |
| `Tests/HeycastTests/` | Swift Testing suites for the pure logic                                                    |
| `Resources/`          | `Info.plist` (version), `release-identity.txt`, app icon                                   |
| `scripts/`            | build, bundle, signing and icon scripts; `Makefile` wraps them                             |
| `.github/workflows/`  | `ci.yml` (tests, manual signing job), `release.yml` (tag release)                          |
| `docs/`               | user references: keymaps, palette, snippets                                                |

## Tests

`make test` covers pure logic only; panel, event tap, hotkey and TCC code are
not unit-tested. Tests import the executable with `@testable`.

CI runs flatlog and `make test` on `macos-15` for pushes to `main` and PRs,
skipping docs-only changes.

## Next

- More result sources: windows, files, system settings and commands
