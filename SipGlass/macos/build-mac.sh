#!/bin/sh
# Local build using Apple's SDK and the pre-rendered artwork.
set -eu
cd "$(dirname "$0")"
mkdir -p build
app="build/SipGlass.app"
if [ -e "$app" ]; then
    app="build/SipGlass-$(date +%Y%m%d-%H%M%S).app"
fi
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Info.plist "$app/Contents/"
cp Resources/Glass.dat Resources/SipGlass.icns "$app/Contents/Resources/"
xcrun --sdk macosx clang -fobjc-arc -std=gnu11 -O2 -arch x86_64 -arch arm64 \
  -mmacosx-version-min=11.0 -framework Cocoa -framework CoreGraphics \
  SipGlass.m -lz -o "$app/Contents/MacOS/SipGlass"
codesign --force --sign - --timestamp=none "$app"
codesign --verify --strict --verbose=2 "$app"
printf 'Built %s/%s\n' "$(pwd)" "$app"
