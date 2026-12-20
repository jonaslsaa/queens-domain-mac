#!/bin/bash
# build-runtime.sh: assemble the Wine 10 + DXMT runtime from pinned upstream releases.
# Usage: runtime/build-runtime.sh <output-dir> [download-cache-dir]
# Output layout: <out>/bin/wine, <out>/lib/..., <out>/lib/wine/... (DXMT installed as builtin DLLs)
set -euo pipefail
OUT="${1:?usage: build-runtime.sh <output-dir> [cache-dir]}"
CACHE="${2:-${TMPDIR:-/tmp}/qd-runtime-cache}"
mkdir -p "$CACHE"

# name | url | sha256
PARTS="
WS12WineSikarugir10.0_6.tar.xz|https://github.com/Sikarugir-App/Engines/releases/download/v1.0/WS12WineSikarugir10.0_6.tar.xz|9da7ee0cbf386522f3a9906943726d9c3c125dbbd9ab120e3cde80e88d6091b2
Template-1.0.31.tar.xz|https://github.com/Sikarugir-App/Template/releases/download/v1.0/Template-1.0.31.tar.xz|39f8d3ee1bfbb6f106cddef7a6106159b49d4ac5427e7f138f1284e7091a81f5
dxmt-v0.81.tar.gz|https://github.com/3Shain/dxmt/releases/download/v0.81/dxmt-v0.81.tar.gz|476e59eccd974c3dc74510ea8a9d8d923684414ff1a67c3c76d919cc05eccbe3
"
for line in $PARTS; do
  IFS='|' read -r name url sum <<<"$line"
  f="$CACHE/$name"
  if [ ! -f "$f" ] || [ "$(shasum -a 256 "$f" | cut -d' ' -f1)" != "$sum" ]; then
    echo "downloading $name"; curl -fL --retry 3 -o "$f.part" "$url"; mv "$f.part" "$f"
  fi
  [ "$(shasum -a 256 "$f" | cut -d' ' -f1)" = "$sum" ] || { echo "checksum mismatch: $name" >&2; exit 1; }
done

W="$(mktemp -d)"; trap 'rm -rf "$W"' EXIT
rm -rf "$OUT"; mkdir -p "$OUT"
# 1. Wine engine
tar -xJf "$CACHE/WS12WineSikarugir10.0_6.tar.xz" -C "$W"
ditto "$W/wswine.bundle" "$OUT"
# 2. Runtime libraries (GnuTLS, FreeType, SDL2, GStreamer, ...) from the Sikarugir template
tar -xJf "$CACHE/Template-1.0.31.tar.xz" -C "$W" 'Template-1.0.31.app/Contents/Frameworks'
ditto "$W/Template-1.0.31.app/Contents/Frameworks" "$OUT/lib"
rm -rf "$OUT/lib/SikarugirSdk.framework"   # wrapper UI SDK, not used by Wine
# 3. DXMT as Wine builtin DLLs (keep Wine's originals for rollback)
tar -xzf "$CACHE/dxmt-v0.81.tar.gz" -C "$W"
mkdir -p "$OUT/engine-stock-dlls"
for arch in x86_64 i386; do
  for dll in d3d11 dxgi d3d10core winemetal; do
    stock="$OUT/lib/wine/$arch-windows/$dll.dll"
    [ -f "$stock" ] && cp "$stock" "$OUT/engine-stock-dlls/$arch-$dll.dll"
    cp "$W/v0.81/$arch-windows/$dll.dll" "$OUT/lib/wine/$arch-windows/$dll.dll"
  done
done
cp "$W/v0.81/x86_64-unix/winemetal.so" "$OUT/lib/wine/x86_64-unix/winemetal.so"
cat > "$OUT/RUNTIME-INFO.txt" <<INFO
engine: Sikarugir WS12WineSikarugir10.0_6 (Wine 10.0), https://github.com/Sikarugir-App/Engines
libraries: Sikarugir Template-1.0.31 Contents/Frameworks, https://github.com/Sikarugir-App/Template
dxmt: v0.81, https://github.com/3Shain/dxmt
INFO
echo "runtime ready: $OUT"
