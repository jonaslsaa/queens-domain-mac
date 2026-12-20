#!/bin/bash
# Queens Domain for Mac: installer.
#   curl -fsSL https://raw.githubusercontent.com/jonaslsaa/queens-domain-mac/main/install.sh | bash
# Installs "Queens Domain.app" into ~/Applications:
#   1. downloads the app shell (launcher + helper tools) from this project's latest GitHub release;
#   2. downloads Wine 10 (Sikarugir build) and DXMT from their official releases, checks their SHA-256
#      sums and assembles the runtime inside the app.
# No game files are downloaded: you need your own copy of Queen's Domain from GOG.
# Re-running updates the app and keeps your settings and saves.
set -euo pipefail
REPO="jonaslsaa/queens-domain-mac"
DEST_DIR="${QD_INSTALL_DIR:-$HOME/Applications}"
APP="$DEST_DIR/Queens Domain.app"

say() { printf '\033[1m==> %s\033[0m\n' "$*"; }
die() { printf '\033[31mError: %s\033[0m\n' "$*" >&2; exit 1; }

[ "$(uname -s)" = Darwin ] || die "this installer is for macOS."
[ "$(sysctl -n hw.optional.arm64 2>/dev/null)" = 1 ] || die "a Mac with Apple silicon (M1 or later) is required."
if ! /usr/bin/arch -x86_64 /usr/bin/true 2>/dev/null; then
  say "Installing Rosetta 2 (needed to run the Windows game)…"
  softwareupdate --install-rosetta --agree-to-license || die "could not install Rosetta 2. Run: softwareupdate --install-rosetta --agree-to-license"
fi
free_gb=$(df -g "$HOME" | awk 'NR==2 {print $4}')
[ "${free_gb:-0}" -ge 8 ] || die "at least 8 GB of free disk space is needed (runtime ~1 GB, game ~2 GB, plus room for setup)."

WORK="$(mktemp -d)"; trap 'rm -rf "$WORK"' EXIT
say "Downloading the app from github.com/${REPO}…"
if [ -n "${QD_APP_ZIP:-}" ]; then cp "$QD_APP_ZIP" "$WORK/app.zip"   # testing: local build
else curl -fL --retry 3 --progress-bar -o "$WORK/app.zip" "https://github.com/$REPO/releases/latest/download/Queens-Domain-app.zip"; fi
ditto -x -k "$WORK/app.zip" "$WORK"
NEW="$WORK/Queens Domain.app"
[ -x "$NEW/Contents/MacOS/QueensDomain" ] || die "the downloaded app is incomplete."

# Reuse the runtime from an existing install when it is the same version, else build it.
if [ -f "$APP/Contents/Resources/wine-dxmt/RUNTIME-INFO.txt" ] &&
   grep -q "dxmt: v0.81" "$APP/Contents/Resources/wine-dxmt/RUNTIME-INFO.txt"; then
  say "Keeping the Wine + DXMT runtime already installed."
  mv "$APP/Contents/Resources/wine-dxmt" "$NEW/Contents/Resources/wine-dxmt"
else
  say "Downloading and assembling Wine 10 + DXMT (about 300 MB download)…"
  "$NEW/Contents/Resources/build-runtime.sh" "$NEW/Contents/Resources/wine-dxmt" "${QD_RUNTIME_CACHE:-$WORK/cache}"
fi
# Keep an optional, user-added GPTK runtime
[ -d "$APP/Contents/Resources/wine" ] && mv "$APP/Contents/Resources/wine" "$NEW/Contents/Resources/wine"
# Keep the game icon the launcher extracted earlier
[ -f "$APP/Contents/Resources/AppIcon.icns" ] && [ -f "$HOME/Library/Application Support/Queens Domain/.icon-set" ] &&
  cp "$APP/Contents/Resources/AppIcon.icns" "$NEW/Contents/Resources/AppIcon.icns"

mkdir -p "$DEST_DIR"
rm -rf "$APP"
mv "$NEW" "$APP"
xattr -dr com.apple.quarantine "$APP" 2>/dev/null || true
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$APP" >/dev/null 2>&1 || true

say "Installed: $APP"
cat <<EOF

Next: open "Queens Domain" from ~/Applications (or Launchpad/Spotlight).
On first launch it asks for your GOG installer (setup_queens_domain_….exe)
or an existing Windows game folder, then sets everything up (a few minutes).

Settings: ~/Library/Application Support/Queens Domain/config.sh
Saves:    ~/Documents/Queens Domain Saves
Logs:     ~/Library/Logs/Queens Domain
EOF
