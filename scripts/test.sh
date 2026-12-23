#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
app="${1:-build/TeX Lens.app}"
codesign --verify --strict --deep "$app"
mkdir -p build
swiftc -O Sources/Shortcut.swift tests/ShortcutTests.swift -o build/test-shortcuts
build/test-shortcuts
swiftc -O Sources/SelectionGeometry.swift tests/SelectionGeometryTests.swift -o build/test-geometry
build/test-geometry
swiftc -O Sources/Recognition.swift tests/RecognitionTests.swift -o build/test-ocr
build/test-ocr "$app/Contents/MacOS/llama-mtmd-cli"
