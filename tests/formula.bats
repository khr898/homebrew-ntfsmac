#!/usr/bin/env bats
# tests/formula.bats — 2-brew-formula acceptance (ntfsmac PLAN.md §6, L4), moved here
# from the main ntfsmac repo's tests/cli/formula.bats: the formula lives in this tap
# repo now, not the main repo, so its own test travels with it.

setup() {
  REPO_ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
  FORMULA="$REPO_ROOT/Formula/ntfsmac.rb"
}

@test "Formula/ntfsmac.rb exists" {
  [ -f "$FORMULA" ]
}

@test "formula targets the khr898/ntfsmac tap source, not homebrew-core or a fork" {
  run grep -c 'github.com/khr898/ntfsmac' "$FORMULA"
  [ "$status" -eq 0 ]
}

@test "formula does not produce a cask (L4)" {
  run grep -c '^cask ' "$FORMULA"
  [ "$status" -ne 0 ]
}

@test "formula requires arm64 (L7)" {
  run grep -c 'depends_on arch: :arm64' "$FORMULA"
  [ "$status" -eq 0 ]
}

@test "formula has no literal YOURUSERNAME placeholder (L10)" {
  run grep -c 'YOURUSERNAME' "$FORMULA"
  [ "$status" -ne 0 ]
}

@test "formula post-install strips com.apple.quarantine from its own install tree" {
  grep -qF '"-dr", "com.apple.quarantine", "{{prefix}}"' "$FORMULA"
}

@test "post_uninstall removes the CLI's own folders and only ntfsmac's legacy state (D8)" {
  grep -q 'def post_uninstall' "$FORMULA"
  grep -qF 'Library/Application Support/ntfsmac-cli' "$FORMULA"
  grep -qF 'Library/Logs/ntfsmac-cli' "$FORMULA"
  # Legacy ~/.anylinuxfs is shared with a standalone anylinuxfs: kept when that formula is installed.
  grep -qF 'Formula["anylinuxfs"]' "$FORMULA"
  # Never the GUI's folders or runtime.
  ! grep -qF 'ntfsmac-app' "$FORMULA"
  ! grep -qF 'Application Support/com.khr898.ntfsmac' "$FORMULA"
}

@test "declares the build-only toolchain a source-build install actually needs (xz, llvm/lld)" {
  run grep -c 'depends_on "xz" => :build' "$FORMULA"
  [ "$status" -eq 0 ]
  run grep -c 'depends_on "llvm" => :build' "$FORMULA"
  [ "$status" -eq 0 ]
}

@test "stages lock.sh and sources.lock for Alpine runtime pin resolution" {
  run grep -c 'build/lib/lock.sh' "$FORMULA"
  [ "$status" -eq 0 ]
  run grep -c 'build/sources.lock' "$FORMULA"
  [ "$status" -eq 0 ]
}

@test "stages pf firewall anchor template" {
  run grep -c 'cli/pf' "$FORMULA"
  [ "$status" -eq 0 ]
}

@test "stages product-info.plist canonical product metadata" {
  run grep -c 'product-info.plist' "$FORMULA"
  [ "$status" -eq 0 ]
}

@test "test block verifies healthy: true rather than matching healthy: false" {
  run grep -F 'assert_match(/"healthy":\s*true/' "$FORMULA"
  [ "$status" -eq 0 ]
}

@test "brew audit --strict is clean" {
  if ! command -v brew >/dev/null 2>&1; then
    skip "brew not installed in this environment"
  fi
  # `brew audit` refuses a bare path — it needs the formula resolvable by name inside a
  # real tap (a git repo). Register a scratch tap, copy the formula in, audit, clean up.
  local tap_dir was_tapped=0
  tap_dir="$(brew --repository)/Library/Taps/khr898/homebrew-ntfsmac"
  if [[ -d "$tap_dir" ]]; then
    was_tapped=1
  else
    brew tap-new khr898/ntfsmac >/dev/null 2>&1
  fi
  # Put back whatever the installed tap had, so the test never leaves Homebrew's copy modified.
  local had_formula=0
  if [[ -f "$tap_dir/Formula/ntfsmac.rb" ]]; then
    had_formula=1
    cp "$tap_dir/Formula/ntfsmac.rb" "$BATS_TEST_TMPDIR/ntfsmac.rb.bak"
  fi
  cp "$FORMULA" "$tap_dir/Formula/ntfsmac.rb"

  run brew audit --strict khr898/ntfsmac/ntfsmac

  if [[ $had_formula -eq 1 ]]; then
    cp "$BATS_TEST_TMPDIR/ntfsmac.rb.bak" "$tap_dir/Formula/ntfsmac.rb"
  else
    rm -f "$tap_dir/Formula/ntfsmac.rb"
  fi
  if [[ $was_tapped -eq 0 ]]; then
    brew untap khr898/ntfsmac >/dev/null 2>&1
  fi

  if [[ "$status" -ne 0 && "$output" == *"Your Xcode"* && "$output" == *"is too outdated"* ]]; then
    skip "brew audit requires newer Xcode in this local environment"
  fi

  [ "$status" -eq 0 ]
}

@test "formula post-install is declarative and never downloads a guest (T16c, current Homebrew)" {
  ! grep -q 'def post_install$' "$FORMULA"
  grep -q 'post_install_steps do' "$FORMULA"
  ! grep -q '"init"' "$FORMULA"
}

@test "formula installs the bundled guest beside the CLI libs, verified against guest.lock (T16c)" {
  grep -qF '(libexec/"ntfsmac/guest").install "vendor/guest/guest.tar.xz"' "$FORMULA"
  grep -qF '"build/guest.lock"' "$FORMULA"
  grep -qF 'GUEST_ARCHIVE_SHA256' "$FORMULA"
  grep -qF 'odie' "$FORMULA"
}

@test "formula dispatcher provides help and uninstall commands" {
  run grep -c 'uninstall) exec' "$FORMULA"
  [ "$status" -eq 0 ]
  run grep -c 'print_help' "$FORMULA"
  [ "$status" -eq 0 ]
}

@test "formula caveats document Full Disk Access guidance" {
  run grep -c 'Full Disk Access' "$FORMULA"
  [ "$status" -eq 0 ]
}


# khr898/ntfsmac#30: `ntfsmac mount` re-execs itself under sudo from the Cellar, sudo drops
# NTFSMAC_PREFIX, and the root-mode resolver used to search only /usr/local/ntfsmac. Lays out the
# tree exactly as `def install` does, from the ntfsmac repo's own cli/, and resolves as root with
# a sudo-like scrubbed environment. NTFSMAC_SRC points at that repo (default: the sibling checkout).
@test "root-mode resolver finds anylinuxfs inside the formula's own install tree (#30)" {
  local src="${NTFSMAC_SRC:-$HOME/Projects/ntfsmac}"
  [ -r "$src/cli/lib/resolve-vendor-bin.sh" ] || skip "ntfsmac source not found at $src (set NTFSMAC_SRC)"

  local tmp tree
  tmp="$(cd -P "$(mktemp -d)" && pwd)"
  tree="$tmp/Cellar/ntfsmac/1.0"
  mkdir -p "$tree/bin" "$tree/libexec/ntfsmac/commands" "$tree/libexec/ntfsmac/lib"
  cp "$src"/cli/commands/*.sh "$tree/libexec/ntfsmac/commands/"
  cp "$src"/cli/lib/*.sh "$tree/libexec/ntfsmac/lib/"
  printf '#!/bin/sh\n' > "$tree/bin/anylinuxfs"
  chmod +x "$tree/bin/anylinuxfs"

  # NTFSMAC_PREFIX stands in for "this Mac has no /usr/local/ntfsmac" (that prefix wins when present).
  run env -i PATH=/usr/bin:/bin HOME="$tmp" NTFSMAC_EFFECTIVE_UID=0 NTFSMAC_PREFIX="$tmp/no-usr-local-ntfsmac" \
    bash -c "source '$tree/libexec/ntfsmac/lib/resolve-vendor-bin.sh'; resolve_vendor_bin anylinuxfs"
  rm -rf "$tmp"
  [ "$status" -eq 0 ]
  [ "$output" = "$tree/bin/anylinuxfs" ]
}

@test "formula installs the CLI lib dir (resolver included) next to its commands (#30)" {
  run grep -c '(libexec/"ntfsmac/lib").install Dir\["cli/lib/\*.sh"\]' "$FORMULA"
  [ "$status" -eq 0 ]
  run grep -c '(libexec/"ntfsmac/commands").install Dir\["cli/commands/\*.sh"\]' "$FORMULA"
  [ "$status" -eq 0 ]
}

@test "formula test block asserts root-mode resolution is ok (#30)" {
  run grep -c 'root_resolution":"ok"' "$FORMULA"
  [ "$status" -eq 0 ]
}

@test "formula takes its version from the release url (an explicit version is redundant to brew audit)" {
  grep -qE '^  url "https://github.com/khr898/ntfsmac/releases/download/v[0-9]+\.[0-9]+\.[0-9]+/ntfsmac-cli-v[0-9]+\.[0-9]+\.[0-9]+\.tar\.gz"$' "$FORMULA"
  ! grep -qE '^  version ' "$FORMULA" || false
}
