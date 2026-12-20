#!/bin/bash
# package-release.sh: build the release asset dist/Queens-Domain-app.zip.
# The zip holds the app shell only (launcher, icon, helper tools, runtime build script): no Wine, no
# game files. install.sh downloads it and builds the Wine + DXMT runtime from upstream on the user's Mac.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/dist"; STAGE="$(mktemp -d)"; trap 'rm -rf "$STAGE"' EXIT
APP="$STAGE/Queens Domain.app"
HOME_BACKUP="$HOME"; HOME="$STAGE/home"   # build-app.sh must not see the developer's own icon state
"$ROOT/scripts/build-app.sh" "$APP" --no-runtime
HOME="$HOME_BACKUP"
install -m 755 "$ROOT/runtime/build-runtime.sh" "$APP/Contents/Resources/build-runtime.sh"
codesign --force --sign - "$APP/Contents/Resources/bin/winid" "$APP/Contents/Resources/bin/peicon"
mkdir -p "$OUT"; rm -f "$OUT/Queens-Domain-app.zip"
( cd "$STAGE" && ditto -c -k --norsrc --noextattr --noqtn --keepParent "Queens Domain.app" "$OUT/Queens-Domain-app.zip" )
shasum -a 256 "$OUT/Queens-Domain-app.zip" | tee "$OUT/Queens-Domain-app.zip.sha256"
