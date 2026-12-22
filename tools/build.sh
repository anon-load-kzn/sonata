#!/bin/sh
# Build Sonata packages into dist/:
#   sonata-<version>.love               - any system with LÖVE 11.5 installed (Linux, macOS, Windows)
#   Sonata-<version>-windows-64bit.zip  - Windows 7+ 64-bit, no installation needed
#   Sonata-<version>-windows-32bit.zip  - Windows 7+ 32-bit
#
# Usage: tools/build.sh [version]          (needs: zip, unzip, curl)
# The official LÖVE Windows zips are downloaded once into dist/cache/.
set -eu

VERSION=${1:-dev}
LOVE=11.5
ROOT=$(cd "$(dirname "$0")/.." && pwd)
DIST="$ROOT/dist"
CACHE="$DIST/cache"
WORK="$DIST/work"
export TZ=UTC                      # zip stores local times: keep them neutral
STAMP=202601010000                 # fixed file dates, so builds are reproducible

rm -rf "$WORK" "$DIST"/*.love "$DIST"/*.zip
mkdir -p "$CACHE" "$WORK/game"

# 1. The game itself: a .love file is a zip with main.lua at its root
cd "$ROOT"
cp -r conf.lua lang.lua main.lua midi.lua piano.lua scene.lua fonts songs LICENSE "$WORK/game/"
find "$WORK/game" -exec touch -t "$STAMP" {} +
(cd "$WORK/game" && zip -9 -X -q -r "$DIST/sonata-$VERSION.love" .)
echo "built dist/sonata-$VERSION.love"

# 2. Windows: append the .love to love.exe and ship it with LÖVE's DLLs
for arch in 64 32; do
  src="love-$LOVE-win$arch"
  [ -f "$CACHE/$src.zip" ] ||
    curl -fL -o "$CACHE/$src.zip" "https://github.com/love2d/love/releases/download/$LOVE/$src.zip"
  rm -rf "$WORK/$src" && unzip -q "$CACHE/$src.zip" -d "$WORK"
  out="$WORK/Sonata"
  rm -rf "$out" && mkdir -p "$out"
  cat "$WORK/$src/love.exe" "$DIST/sonata-$VERSION.love" > "$out/Sonata.exe"
  cp "$WORK/$src"/*.dll "$out/"
  cp "$WORK/$src/license.txt" "$out/LICENSE-LOVE.txt"
  cp "$ROOT/LICENSE" "$out/LICENSE.txt"
  cat > "$out/README.txt" <<EOF
SONATA $VERSION - a rhythm game with classical music
Double-click Sonata.exe to play. Nothing to install.

Keys: S D K L (Extreme: A S D J K L). Arrows: choose. Enter: play. Esc: pause/back.
Tab: language (English / Russian). F11: fullscreen.
Your own songs: put .mid files in %APPDATA%\\sonata\\songs (the menu shows the exact folder)

Free software (GPL-3.0): https://github.com/anon-load-kzn/sonata
Built with LÖVE $LOVE (zlib license, see LICENSE-LOVE.txt).
EOF
  sed -i 's/$/\r/' "$out/README.txt"            # Windows line endings for Notepad
  find "$out" -exec touch -t "$STAMP" {} +
  (cd "$WORK" && zip -9 -X -q -r "$DIST/Sonata-$VERSION-windows-${arch}bit.zip" Sonata)
  echo "built dist/Sonata-$VERSION-windows-${arch}bit.zip"
done

rm -rf "$WORK"
cd "$DIST" && sha256sum ./*.love ./*.zip > SHA256SUMS.txt && cat SHA256SUMS.txt
