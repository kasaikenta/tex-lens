#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
app="$HOME/Applications/TeX Lens.app"
if [[ -e "$app" ]]; then
    echo "Already installed at $app. See README.md for updates." >&2
    exit 1
fi
./scripts/setup.sh
./scripts/test.sh
mkdir -p "$HOME/Applications"
ditto 'build/TeX Lens.app' "$app"
codesign --verify --deep --strict "$app"
open "$app" --args --enable-login --show
