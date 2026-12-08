#!/usr/bin/env bats
# tests/cask.bats — T21 cask acceptance: the GUI DMG through this tap.

setup() {
  REPO_ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
  CASK="$REPO_ROOT/Casks/ntfsmac.rb"
}

@test "cask installs the release DMG's app, pinned by sha256, Apple Silicon and macOS 13+ only" {
  grep -qF 'url "https://github.com/khr898/ntfsmac/releases/download/v#{version.major_minor}/ntfsmac-gui-v#{version}.dmg"' "$CASK"
  grep -qE '^  sha256 "[0-9a-f]{64}"$' "$CASK"
  grep -qF 'app "ntfsmac.app"' "$CASK"
  grep -qF 'depends_on arch: :arm64' "$CASK"
  grep -qF 'depends_on macos: :ventura' "$CASK"
}

@test "cask leaves updates to the app itself" {
  grep -qF 'auto_updates true' "$CASK"
}

@test "cask clears quarantine on the installed ad-hoc-signed app only" {
  grep -qF '"-dr", "com.apple.quarantine", "{{appdir}}/ntfsmac.app"' "$CASK"
  ! grep -qE '^\s*(postflight|preflight|uninstall_postflight|uninstall_preflight) do' "$CASK"
}

@test "cask uninstall refuses while a drive is mounted, before anything is removed (D10)" {
  grep -q 'uninstall_preflight_steps do' "$CASK"
  grep -qF '/sbin/mount -t nfs' "$CASK"
}

@test "plain uninstall quits the app and removes helper, runtime, guest, settings, logs, prefs (D9)" {
  grep -qF 'quit:      "com.khr898.ntfsmac"' "$CASK"
  grep -qF 'launchctl: "com.khr898.ntfsmac.helper"' "$CASK"
  for path in \
    "/Library/PrivilegedHelperTools/com.khr898.ntfsmac.helper" \
    "/Library/LaunchDaemons/com.khr898.ntfsmac.helper.plist" \
    "/Library/Application Support/com.khr898.ntfsmac" \
    "/private/var/db/com.khr898.ntfsmac" \
    "~/Library/Application Support/ntfsmac-app" \
    "~/Library/Application Support/ntfsmac" \
    "~/Library/Logs/ntfsmac-app" \
    "~/Library/Preferences/com.khr898.ntfsmac.plist"; do
    grep -qF "\"$path\"" "$CASK"
  done
  for op in mount unmount install remove uninstall teardown; do
    grep -qF "\"com.khr898.ntfsmac.$op\"" "$CASK"
  done
}

@test "cask never touches the CLI's install or folders (D8)" {
  ! grep -qF '/usr/local/ntfsmac' "$CASK"
  ! grep -qF 'ntfsmac-cli' "$CASK"
  ! grep -qF '.anylinuxfs' "$CASK"
}

@test "brew style and audit --strict are clean" {
  command -v brew >/dev/null 2>&1 || skip "brew not installed in this environment"
  run brew style "$CASK"
  [ "$status" -eq 0 ]
  local tap_dir was_tapped=0
  tap_dir="$(brew --repository)/Library/Taps/khr898/homebrew-ntfsmac"
  if [[ -d "$tap_dir" ]]; then was_tapped=1; else brew tap-new khr898/ntfsmac >/dev/null 2>&1; fi
  mkdir -p "$tap_dir/Casks"
  local had_cask=0
  [[ -f "$tap_dir/Casks/ntfsmac.rb" ]] && had_cask=1 && cp "$tap_dir/Casks/ntfsmac.rb" "$BATS_TEST_TMPDIR/ntfsmac.rb.bak"
  cp "$CASK" "$tap_dir/Casks/ntfsmac.rb"
  run brew audit --strict --cask khr898/ntfsmac/ntfsmac
  if [[ $had_cask -eq 1 ]]; then cp "$BATS_TEST_TMPDIR/ntfsmac.rb.bak" "$tap_dir/Casks/ntfsmac.rb"; else rm -f "$tap_dir/Casks/ntfsmac.rb"; fi
  [[ $was_tapped -eq 0 ]] && brew untap khr898/ntfsmac >/dev/null 2>&1
  echo "$output"
  [ "$status" -eq 0 ]
}
