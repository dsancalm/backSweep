#!/bin/bash
# Builds build/backSweep.app for Apple silicon and Intel.
# Usage: scripts/build-app.sh [version]
set -euo pipefail
cd "$(dirname "$0")/.."

version="${1:-0.0.0}"
app=build/backSweep.app
contents="$app/Contents"

swift build -c release --arch arm64 --arch x86_64 --product BackSweep
binary="$(swift build -c release --arch arm64 --arch x86_64 --product BackSweep --show-bin-path)/BackSweep"

rm -rf "$app"
mkdir -p "$contents/MacOS" "$contents/Resources"
cp "$binary" "$contents/MacOS/backSweep"
cp Resources/Info.plist "$contents/Info.plist"
cp -R Resources/en.lproj Resources/es.lproj "$contents/Resources/"
cp LICENSE "$contents/Resources/LICENSE.txt"

/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $version" -c "Set :CFBundleVersion $version" \
    "$contents/Info.plist"

iconset=build/AppIcon.iconset
rm -rf "$iconset"
mkdir -p "$iconset"
for size in 16 32 128 256 512; do
    sips -z "$size" "$size" Resources/AppIcon.png --out "$iconset/icon_${size}x${size}.png" > /dev/null
    sips -z $((size * 2)) $((size * 2)) Resources/AppIcon.png --out "$iconset/icon_${size}x${size}@2x.png" > /dev/null
done
iconutil --convert icns "$iconset" --output "$contents/Resources/AppIcon.icns"

# Ad hoc signature: without a paid Apple account the app cannot be notarized, and Apple silicon needs a signature.
codesign --force --sign - "$app"
codesign --verify --strict "$app"
echo "$app"
