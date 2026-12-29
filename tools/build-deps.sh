#!/bin/bash
# Downloads and builds what Slovo needs: the packages of Blood, and the native engines from pinned
# commits into .deps/, with their libraries copied into speech/vendor and voice/vendor. Needs blood, cmake, cargo and Xcode's command line tools.
#
#     tools/build-deps.sh
set -euo pipefail
cd "$(dirname "$0")/.."

# The oldest macOS the app promises. Without it the libraries would only fit this Mac's version.
MACOSX_DEPLOYMENT_TARGET=$(plutil -extract LSMinimumSystemVersion raw app/bundle/Info.plist)
export MACOSX_DEPLOYMENT_TARGET
# xn-ptts asks for the processor of the building Mac, which crashes on older ones. Empty wins over that.
export RUSTFLAGS=""
unset CARGO_ENCODED_RUSTFLAGS
jobs=$(sysctl -n hw.ncpu)

blood pkg fetch

# fetch NAME URL COMMIT
fetch() {
    if [ ! -d ".deps/$1/.git" ]; then git init -q ".deps/$1"; fi
    if [ "$(git -C ".deps/$1" rev-parse -q --verify HEAD || true)" != "$3" ]; then
        git -C ".deps/$1" fetch -q --depth 1 "$2" "$3"
        git -C ".deps/$1" checkout -q --force --detach "$3"
    fi
    # CMake refuses a build that was begun when this project was in another folder.
    if [ -f ".deps/$1/build/CMakeCache.txt" ] && ! grep -qxF "CMAKE_HOME_DIRECTORY:INTERNAL=$(pwd -P)/.deps/$1" ".deps/$1/build/CMakeCache.txt"; then
        rm -rf ".deps/$1/build"
    fi
}

fetch transcribe.cpp https://github.com/handy-computer/transcribe.cpp fcdf11ce393741db1bf7a84c9d3b6d74c6684866
cmake -S .deps/transcribe.cpp -B .deps/transcribe.cpp/build -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_OSX_DEPLOYMENT_TARGET="$MACOSX_DEPLOYMENT_TARGET" \
    -DTRANSCRIBE_BUILD_TESTS=OFF -DTRANSCRIBE_BUILD_EXAMPLES=OFF
cmake --build .deps/transcribe.cpp/build --target transcribe -j "$jobs"
speech/vendor.sh

fetch xn-ptts https://github.com/gradium-ai/xn-ptts 443cd5077f395498aed68535892fe0a502a39229
(cd .deps/xn-ptts && cargo build --release --locked -p ptts-ffi)
voice/vendor.sh
# The licenses of every Rust library in it, which whoever gets the app must get too.
cargo metadata --locked --format-version 1 --filter-platform aarch64-apple-darwin --manifest-path .deps/xn-ptts/Cargo.toml |
    jq -r '.packages[] | select(.source) | [.manifest_path, "\(.name) \(.version), \(.license // "see below")", "Copyright (c) \(.authors | join(", ")), \(.repository // "")"] | join("|")' |
    while IFS='|' read -r manifest title authors; do
        printf '\n===== %s =====\n' "$title"
        texts=$(find "$(dirname "$manifest")" -maxdepth 1 -type f \( -iname 'license*' -o -iname 'copying*' -o -iname 'notice*' \) -exec cat {} +)
        # Some come without a text. All of those in the app may be used under the MIT license.
        if [ -n "$texts" ]; then printf '%s\n' "$texts"; else
            printf '%s\n\n' "$authors"
            sed -n '/^Permission is/,$p' .deps/transcribe.cpp/LICENSE
        fi
    done > voice/vendor/licenses.txt

# v1.2.0. Everything inside one file, for any Apple silicon Mac, and no web page downloaded while building.
fetch llama.cpp https://github.com/ggml-org/llama.cpp 7b923e60af99239b876f33c192b736623ab573cf
cmake -S .deps/llama.cpp -B .deps/llama.cpp/build -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_OSX_DEPLOYMENT_TARGET="$MACOSX_DEPLOYMENT_TARGET" \
    -DBUILD_SHARED_LIBS=OFF -DGGML_NATIVE=OFF -DGGML_OPENMP=OFF -DLLAMA_OPENSSL=OFF \
    -DLLAMA_USE_PREBUILT_UI=OFF -DLLAMA_BUILD_IS_DEV=OFF
cmake --build .deps/llama.cpp/build --target llama-server -j "$jobs"

# The linker only warns about this, and the app would quit at launch on an older Mac.
for file in speech/vendor/lib/*.a voice/vendor/lib/*.a .deps/llama.cpp/build/bin/llama-server; do
    if otool -l "$file" | awk -v most="$MACOSX_DEPLOYMENT_TARGET" '$1 == "minos" && $2 + 0 > most + 0 { found = 1 } END { exit !found }'; then
        echo "build-deps: $file needs a newer macOS than $MACOSX_DEPLOYMENT_TARGET" >&2
        exit 1
    fi
done
