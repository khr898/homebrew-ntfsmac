cask "ntfsmac" do
  version "4.0.241026"
  sha256 "9a8fcf303b4fb390c82845ee9babb685a768dececdebfb6602cb10c3307e0f74"

  url "https://github.com/khr898/ntfsmac/releases/download/v#{version.major_minor}/ntfsmac-gui-v#{version}.dmg"
  name "ntfsmac"
  desc "Menu bar app for NTFS read/write on Apple Silicon"
  homepage "https://github.com/khr898/ntfsmac"

  livecheck do
    url :url
    regex(/ntfsmac-gui-v?(\d+(?:\.\d+)+)\.dmg/i)
    strategy :github_latest do |json, regex|
      json["assets"]&.map { |asset| asset["name"]&.[](regex, 1) }
    end
  end

  # The app checks for and installs its own updates.
  auto_updates true
  depends_on arch: :arm64
  depends_on macos: :ventura

  app "ntfsmac.app"

  # ntfsmac is ad-hoc signed (no paid Developer ID, no notarization), so Gatekeeper would refuse
  # to open the quarantined copy. Clear quarantine on the installed app only.
  postflight_steps do
    run "/usr/bin/xattr", args:           ["-dr", "com.apple.quarantine", "{{appdir}}/ntfsmac.app"],
                          must_succeed:   false,
                          print_stderr:   false,
                          writable_paths: ["ntfsmac.app"],
                          writable_base:  :appdir
  end

  # Never pull the runtime out from under a live mount (D10): stop before anything is removed.
  uninstall_preflight_steps do
    run "/bin/sh", args: ["-c", "if /sbin/mount -t nfs | /usr/bin/grep -q .; then " \
                                "echo 'ntfsmac: a drive is still mounted; unmount it first' >&2; exit 1; fi"]
  end

  # The helper's per-operation authorization rights and its Full Disk Access entry.
  uninstall_postflight_steps do
    run "/usr/bin/security", args: ["authorizationdb", "remove", "com.khr898.ntfsmac.mount"],
                             sudo: true, must_succeed: false, print_stderr: false
    run "/usr/bin/security", args: ["authorizationdb", "remove", "com.khr898.ntfsmac.unmount"],
                             sudo: true, must_succeed: false, print_stderr: false
    run "/usr/bin/security", args: ["authorizationdb", "remove", "com.khr898.ntfsmac.install"],
                             sudo: true, must_succeed: false, print_stderr: false
    run "/usr/bin/security", args: ["authorizationdb", "remove", "com.khr898.ntfsmac.remove"],
                             sudo: true, must_succeed: false, print_stderr: false
    run "/usr/bin/security", args: ["authorizationdb", "remove", "com.khr898.ntfsmac.uninstall"],
                             sudo: true, must_succeed: false, print_stderr: false
    run "/usr/bin/security", args: ["authorizationdb", "remove", "com.khr898.ntfsmac.teardown"],
                             sudo: true, must_succeed: false, print_stderr: false
    run "/usr/bin/tccutil", args: ["reset", "All", "com.khr898.ntfsmac.helper"],
                            sudo: true, must_succeed: false, print_stderr: false
  end

  # A plain uninstall removes everything the app created (D9): the privileged helper, the runtime
  # and staging trees, and the user's guest, settings, logs and preferences. The CLI is a separate
  # product (D8) and is never touched.
  uninstall launchctl: "com.khr898.ntfsmac.helper",
            quit:      "com.khr898.ntfsmac",
            delete:    [
              "/Library/Application Support/com.khr898.ntfsmac",
              "/Library/LaunchDaemons/com.khr898.ntfsmac.helper.plist",
              "/Library/PrivilegedHelperTools/com.khr898.ntfsmac.helper",
              "/private/var/db/com.khr898.ntfsmac",
              "~/Library/Application Support/ntfsmac",
              "~/Library/Application Support/ntfsmac-app",
              "~/Library/Logs/ntfsmac-app",
              "~/Library/Preferences/com.khr898.ntfsmac.plist",
            ]
end
