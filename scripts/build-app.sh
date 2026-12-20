#!/bin/bash
# build-app.sh: assemble "Queens Domain.app" from this repository (for development).
# Usage: scripts/build-app.sh [app-path] [--no-runtime]
#   Copies in the launcher, Info.plist, placeholder icon and helper tools. Wine runtimes already in the
#   bundle (Contents/Resources/wine-dxmt, and the optional GPTK one at Contents/Resources/wine) are kept;
#   if wine-dxmt is missing it is built from upstream with runtime/build-runtime.sh, unless --no-runtime.
#   Needs Xcode Command Line Tools (swiftc). Safe to run repeatedly.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="$HOME/Applications/Queens Domain.app"; RUNTIME=1
for a in "$@"; do case "$a" in --no-runtime) RUNTIME=0 ;; *) APP="$a" ;; esac; done
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT

mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources/bin"
install -m 755 "$ROOT/app/QueensDomain" "$APP/Contents/MacOS/QueensDomain"
install -m 644 "$ROOT/app/Info.plist" "$APP/Contents/Info.plist"
printf 'APPL????' > "$APP/Contents/PkgInfo"

# helper tools (arm64, ad-hoc signed by the linker)
for t in winid peicon makeicon; do
  swiftc -O -o "$TMP/$t" "$ROOT/tools/$t.swift"
done
install -m 755 "$TMP/winid" "$APP/Contents/Resources/bin/winid"    # launcher watchdog, screenshots
install -m 755 "$TMP/peicon" "$APP/Contents/Resources/bin/peicon"  # game icon -> app icon

# placeholder icon (the launcher swaps in the game's own icon after install); keep a game icon already set
if [ ! -f "$APP/Contents/Resources/AppIcon.icns" ] || [ ! -f "$HOME/Library/Application Support/Queens Domain/.icon-set" ]; then
  "$TMP/makeicon" "$TMP/icon.png"
  mkdir -p "$TMP/AppIcon.iconset"
  for s in 16 32 128 256 512; do
    sips -z $s $s "$TMP/icon.png" --out "$TMP/AppIcon.iconset/icon_${s}x${s}.png" >/dev/null
    sips -z $((s*2)) $((s*2)) "$TMP/icon.png" --out "$TMP/AppIcon.iconset/icon_${s}x${s}@2x.png" >/dev/null
  done
  iconutil -c icns -o "$APP/Contents/Resources/AppIcon.icns" "$TMP/AppIcon.iconset"
fi

if [ "$RUNTIME" = 1 ] && [ ! -x "$APP/Contents/Resources/wine-dxmt/bin/wine" ]; then
  "$ROOT/runtime/build-runtime.sh" "$APP/Contents/Resources/wine-dxmt"
fi

touch "$APP"   # refresh Finder/Dock icon cache
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$APP" >/dev/null 2>&1 || true
echo "Built: $APP"
