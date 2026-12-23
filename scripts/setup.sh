#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $(uname -m) == arm64 ]] || { echo 'Apple Silicon is required.' >&2; exit 1; }
model="$HOME/Library/Application Support/TeX Lens/GLM-OCR"
mkdir -p "$model"
fetch() {
    local url="$1" file="$2" sha="$3"
    if [[ -f "$file" ]]; then
        echo "$sha  $file" | shasum -a 256 -c -
        return
    fi
    curl -fL --retry 3 --connect-timeout 20 -o "$file.part" "$url"
    echo "$sha  $file.part" | shasum -a 256 -c -
    mv "$file.part" "$file"
}
release=https://github.com/ggml-org/llama.cpp/releases/download/b13665
weights=https://huggingface.co/ggml-org/GLM-OCR-GGUF/resolve/65a42de1148dbed2297e922b5dbc7d9b70c36578
fetch "$weights/GLM-OCR-Q8_0.gguf" "$model/GLM-OCR-Q8_0.gguf" 45bc244a6446aff850521dc41f18bc8d7105ad5f0c2c8c28af04e7cc4f4d50b1
fetch "$weights/mmproj-GLM-OCR-Q8_0.gguf" "$model/mmproj-GLM-OCR-Q8_0.gguf" 9c4b58e33e316ed142eb5dcb41abec3844d3e6e5dc361ffb782c3fa9d175141f
if [[ "${1:-}" == --models-only ]]; then exit 0; fi
mkdir -p build
fetch "$release/llama-b13665-bin-macos-arm64.tar.gz" build/llama.tar.gz 14bbc8c4fb70ce519b6c3b6483284b8b55bf2faafe376ef278155960573b4fb7
tar -xzf build/llama.tar.gz -C build
./scripts/build.sh
