#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
runtime=build/llama-b13665
[[ -x "$runtime/llama-mtmd-cli" ]] || { echo 'Run ./scripts/setup.sh first' >&2; exit 1; }
app="$PWD/build/TeX Lens.app"
bin="$app/Contents/MacOS"
res="$app/Contents/Resources"
mkdir -p "$bin" "$res"
swiftc -swift-version 5 -target arm64-apple-macos14.0 -O Sources/*.swift -o "$bin/TeXLens"
cp resources/Info.plist "$app/Contents/"
cp "$runtime/LICENSE" "$res/llama.cpp-LICENSE.txt"
cp -L "$runtime"/lib*.1.dylib "$runtime/llama-mtmd-cli" "$bin/"
swift scripts/icon.swift
iconutil -c icns build/AppIcon.iconset -o "$res/AppIcon.icns"
for file in "$bin/"*.dylib "$bin/llama-mtmd-cli"; do
    codesign -s - -f "$file" 2>&1 | grep -v 'replacing existing signature' || [[ ${PIPESTATUS[0]} == 0 ]]
done
codesign --force --sign - --identifier jp.kasaikenta.texlens "$app"
codesign --verify --deep --strict "$app"
echo "$app"
