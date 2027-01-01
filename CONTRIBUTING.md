# Contributing to Heycast

Developer notes. For what the app does, see [README.md](README.md). Setup, commands, architecture, conventions and permission gotchas live in [AGENTS.md](AGENTS.md).

## Pull requests

1. Fork and create a branch.
2. Make your change and pass the [Quality Gate](AGENTS.md#quality-gate).
3. Open a pull request explaining what changed and why; user-facing changes need a `CHANGELOG.md` bullet.

Report bugs through [GitHub issues](https://github.com/ernilambar/heycast/issues).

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
do nothing, run `tccutil reset All net.nilambar.heycast.dev` and grant again.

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
codesign -dvv dist/Heycast.app      # must say Authority=Heycast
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
requirement, publishes the zip and `SHA256SUMS`, and triggers the cask bump in
`ernilambar/homebrew-tap`. The bump needs the `HOMEBREW_TAP_TOKEN` secret, a
token with workflow scope on that repository.

## Next

- More result sources: windows and files
