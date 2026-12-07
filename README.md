# homebrew-ntfsmac

Homebrew tap for [ntfsmac](https://github.com/khr898/ntfsmac) — NTFS read/write on
Apple Silicon macOS. CLI only; the GUI ships as a separate ad-hoc-signed DMG (never
a cask — no paid Developer ID, no notarization).

## Install

```sh
brew tap khr898/ntfsmac
brew install ntfsmac
```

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
brew uninstall ntfsmac
brew untap khr898/ntfsmac
```

`post_uninstall` also removes `~/.anylinuxfs` (rootfs cache) and
`~/Library/Logs/anylinuxfs*.log`.

## Local testing

To try an unreleased ntfsmac build through this formula (e.g. a CLI fix before it ships):

1. In a built ntfsmac checkout (`vendor/bin` populated), make the same tarball the release
   workflow does (`.github/workflows/package-dmg.yml`):

   ```sh
   cd ~/Projects/ntfsmac
   mkdir -p dist
   tar -czf dist/ntfsmac-cli.tar.gz install.sh vendor cli gui/Info.plist build/sources.lock build/lib/lock.sh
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
