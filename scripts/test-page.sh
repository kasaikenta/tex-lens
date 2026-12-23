#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
app="$PWD/build/LensTestPage.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp tests/fixtures/mixed.png "$app/Contents/Resources"
swiftc -parse-as-library tests/TestPage.swift -o "$app/Contents/MacOS/LensTestPage"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>jp.kasaikenta.texlens.testpage</string>
<key>CFBundleName</key><string>LensTestPage</string>
<key>CFBundleExecutable</key><string>LensTestPage</string>
<key>CFBundlePackageType</key><string>APPL</string>
</dict></plist>
PLIST
codesign --sign - --force "$app"
open "$app"
