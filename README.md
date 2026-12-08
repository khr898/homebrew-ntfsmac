# homebrew-ntfsmac

Homebrew tap for [ntfsmac](https://github.com/khr898/ntfsmac) — NTFS read/write on
Apple Silicon macOS. Two separate products: the `ntfsmac` command-line tool (formula) and
the ntfsmac menu-bar app (cask). Install either or both; they never share files, settings
or a guest.

## Install

```sh
brew tap khr898/ntfsmac
brew install ntfsmac          # command-line tool
brew install --cask ntfsmac   # menu-bar app
```

The app is ad-hoc signed (no paid Developer ID, no notarization). The cask clears the
quarantine flag on the installed `ntfsmac.app` so Gatekeeper opens it; it updates itself
(`auto_updates`), so `brew upgrade` leaves it alone unless you pass `--greedy`.

`Formula/ntfsmac.rb` is a source-build formula (no bottle) pinned to a specific
`khr898/ntfsmac` commit via `revision:` — every install builds that exact,
reviewed revision, not whatever is currently on `main`. `brew install --HEAD`
opts into building the moving `main` branch instead, for local dev/testing only.

## Requirements

- Apple Silicon (arm64) Mac
- macOS Ventura (13) or later
- Xcode Command Line Tools (for the source build)

## Uninstall

```sh
brew uninstall ntfsmac          # command-line tool
brew uninstall --cask ntfsmac   # menu-bar app
brew untap khr898/ntfsmac
```

Unmount your drives first; the app's uninstall refuses while a drive is mounted.

- The formula's `post_uninstall` removes the CLI's guest, settings and logs
  (`~/Library/Application Support/ntfsmac-cli`, `~/Library/Logs/ntfsmac-cli`). Older
  releases' `~/.anylinuxfs` is removed too, unless the standalone `anylinuxfs` formula is
  installed (it shares that folder).
- A plain cask uninstall removes everything the app created: the privileged helper and its
  authorization rights, the runtime (`/Library/Application Support/com.khr898.ntfsmac`),
  and the app's guest, settings, logs and preferences
  (`~/Library/Application Support/ntfsmac-app`, `~/Library/Logs/ntfsmac-app`). Because
  Homebrew runs the same uninstall during `brew upgrade --greedy` and `brew reinstall`,
  those reset the app's settings too.

## Local testing

To try an unreleased ntfsmac build through this formula (e.g. a CLI fix before it ships):

1. In a built ntfsmac checkout (`vendor/bin` populated), make the same tarball the release
   workflow does (`.github/workflows/package-dmg.yml`):

   ```sh
   cd ~/Projects/ntfsmac
   mkdir -p dist
   tar -czf dist/ntfsmac-cli.tar.gz --exclude 'vendor/guest/ntfsmac-guest-source*' install.sh vendor cli gui/Info.plist build/sources.lock build/lib/lock.sh build/guest.lock
   shasum -a 256 dist/ntfsmac-cli.tar.gz
   ```

2. In a scratch copy of `Formula/ntfsmac.rb`, point `url` at
   `file:///Users/<you>/Projects/ntfsmac/dist/ntfsmac-cli.tar.gz` and set `sha256` to the value
   above. Don't commit that edit.
3. `brew install --formula ./Formula/ntfsmac.rb`, then `brew test ntfsmac` and a real
   `ntfsmac mount diskXsY` (no `NTFSMAC_PREFIX` set). `ntfsmac diagnose` should report
   `root resolution: ok`.

Tests: `bats tests/formula.bats` (set `NTFSMAC_SRC` if the ntfsmac checkout isn't at
`~/Projects/ntfsmac`).

## Updating the formula

See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

MIT — see [LICENSE](LICENSE).
