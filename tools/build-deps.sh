#!/bin/bash
# Downloads and builds what Slovo needs: the packages of Blood, and the native engines from pinned
# commits into .deps/, with their libraries copied into speech/vendor and voice/vendor. Also builds our
# own listeners/, which lets phones hear the English. Needs blood, cmake, cargo, jq and a C++ compiler:
# Xcode's command line tools, Clang or Visual Studio. On Windows it runs in the bash that comes with
# Git. On Linux tools/linux-packages.sh installs the rest, and wgpu goes into /usr/local.
#
#     tools/build-deps.sh
set -euo pipefail
cd "$(dirname "$0")/.."

jobs=$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo "${NUMBER_OF_PROCESSORS:-2}")
target=$(rustc -vV | tr -d '\r' | awk '$1 == "host:" { print $2 }')
# For the processors that Blood itself builds for. xn-ptts asks for the one of this computer, which
# crashes on older ones. An empty text wins over that.
case $target in
    x86_64-*) RUSTFLAGS="-C target-cpu=x86-64-v3" ;;
    *) RUSTFLAGS="" ;;
esac
export RUSTFLAGS
unset CARGO_ENCODED_RUSTFLAGS
portable=(-DCMAKE_BUILD_TYPE=Release)
case $target in
    *-apple-*)
        # The oldest macOS the app promises. Without it the libraries would only fit this Mac's version.
        MACOSX_DEPLOYMENT_TARGET=$(plutil -extract LSMinimumSystemVersion raw app/bundle/Info.plist)
        export MACOSX_DEPLOYMENT_TARGET
        portable+=(-DCMAKE_OSX_DEPLOYMENT_TARGET="$MACOSX_DEPLOYMENT_TARGET")
        ;;
    *) portable+=(-DGGML_NATIVE=OFF) ;;
esac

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

# download URL SHA256 FOLDER: unpacks an archive into .deps/FOLDER, unless it is there
download() {
    if [ "$(cat ".deps/$3/.sha256" 2>/dev/null)" = "$2" ]; then return; fi
    rm -rf ".deps/$3" && mkdir -p ".deps/$3"
    curl -fsSL -o ".deps/$3/archive" "$1"
    echo "$2  .deps/$3/archive" | sha256sum -c - > /dev/null
    case $1 in
        # The tar of Windows, not that of Git, reads this too.
        *-win-*.zip) "$(cygpath "$SYSTEMROOT")/System32/tar.exe" -xf ".deps/$3/archive" -C ".deps/$3" ;;
        *.zip) unzip -q ".deps/$3/archive" -d ".deps/$3" ;;
        *) tar -xzf ".deps/$3/archive" --strip-components 1 -C ".deps/$3" ;;
    esac
    rm ".deps/$3/archive"
    echo "$2" > ".deps/$3/.sha256"
}

# rust_licenses FOLDER: the licenses of every Rust library in it, which whoever gets the app must get too
rust_licenses() {
    cargo metadata --locked --format-version 1 --filter-platform "$target" --manifest-path "$1/Cargo.toml" |
        jq -r '.packages[] | select(.source) | [(.manifest_path | gsub("\\\\"; "/")), "\(.name) \(.version), \(.license // "see below")", "Copyright (c) \(.authors | join(", ")), \(.repository // "")"] | join("|")' |
        tr -d '\r' |
        while IFS='|' read -r manifest title authors; do
            printf '\n===== %s =====\n' "$title"
            texts=$(find "$(dirname "$manifest")" -maxdepth 1 -type f \( -iname 'license*' -o -iname 'copying*' -o -iname 'notice*' \) -exec cat {} +)
            # The MP3 encoder names the GNU Lesser General Public License only, which rests on the text of the other.
            case $title in mp3lame-*) texts="$texts"$'\n'$(cat "$(dirname "$manifest")"/lame/{LICENSE,COPYING} 2>/dev/null || true) ;; esac
            # Some come without a text. All of those in the app may be used under the MIT license.
            if [ -n "$texts" ]; then printf '%s\n' "$texts"; else
                printf '%s\n\n' "$authors"
                sed -n '/^Permission is/,$p' .deps/transcribe.cpp/LICENSE
            fi
        done
}

fetch transcribe.cpp https://github.com/handy-computer/transcribe.cpp fcdf11ce393741db1bf7a84c9d3b6d74c6684866
cmake -S .deps/transcribe.cpp -B .deps/transcribe.cpp/build "${portable[@]}" -DTRANSCRIBE_BUILD_TESTS=OFF -DTRANSCRIBE_BUILD_EXAMPLES=OFF
cmake --build .deps/transcribe.cpp/build --config Release --target transcribe -j "$jobs"
speech/vendor.sh

fetch xn-ptts https://github.com/gradium-ai/xn-ptts 443cd5077f395498aed68535892fe0a502a39229
(cd .deps/xn-ptts && cargo build --release --locked -p ptts-ffi)
voice/vendor.sh
rust_licenses .deps/xn-ptts > voice/vendor/licenses.txt

(cd listeners && cargo build --release --locked)
rust_licenses listeners > listeners/target/licenses.txt

# v1.2.0 of llama.cpp, whose own programs for Windows and Linux carry the name b13368.
fetch llama.cpp https://github.com/ggml-org/llama.cpp 7b923e60af99239b876f33c192b736623ab573cf
ready=https://github.com/ggml-org/llama.cpp/releases/download/b13368/llama-b13368-bin
case $target in
    *-apple-*)
        # Everything inside one file, for any Apple silicon Mac, and no web page downloaded while building.
        cmake -S .deps/llama.cpp -B .deps/llama.cpp/build "${portable[@]}" \
            -DBUILD_SHARED_LIBS=OFF -DGGML_NATIVE=OFF -DGGML_OPENMP=OFF -DLLAMA_OPENSSL=OFF \
            -DLLAMA_USE_PREBUILT_UI=OFF -DLLAMA_BUILD_IS_DEV=OFF
        cmake --build .deps/llama.cpp/build --target llama-server -j "$jobs"
        # v0.9.9 of audio.cpp, for the text-to-speech models but Phonon. Its own programs lack eSpeak,
        # without which Kokoro cannot say a name that is not in its word list.
        fetch audio.cpp https://github.com/0xShug0/audio.cpp 488cdc6f4b2e16ce01f000c5d93e717e70c0ff76
        cmake -S .deps/audio.cpp -B .deps/audio.cpp/build "${portable[@]}" \
            -DAUDIOCPP_DEPLOYMENT_BUILD=ON -DAUDIOCPP_MODEL_SET=custom "-DAUDIOCPP_MODELS=kokoro_tts,supertonic,pocket_tts,chatterbox_turbo,breeze_tts,ming3_tts,magpie_tts,fish_drama3" -DAUDIOCPP_STATIC_ESPEAK=ON \
            -DENGINE_ENABLE_METAL=ON -DENGINE_ENABLE_OPENMP=OFF -DENGINE_ENABLE_NATIVE_CPU=OFF -DGGML_METAL_EMBED_LIBRARY=ON
        cmake --build .deps/audio.cpp/build --target audiocpp_server -j "$jobs"
        # What it looks for beside itself. Of the words of 100 languages it only needs the English ones.
        words=.deps/audio.cpp/build/bin/espeak-ng-data
        rm -rf "$words" && mkdir -p "$words/lang/gmw"
        (cd .deps/audio.cpp/build/_deps/espeak-static/build/espeak-ng-data && cp phondata phonindex phontab intonations en_dict ../../../../bin/espeak-ng-data/ && cp lang/gmw/en* ../../../../bin/espeak-ng-data/lang/gmw/)
        # The linker only warns about this, and the app would quit at launch on an older Mac.
        for file in speech/vendor/lib/*.a voice/vendor/lib/*.a .deps/llama.cpp/build/bin/llama-server .deps/audio.cpp/build/bin/audiocpp_server listeners/target/release/slovo-listeners; do
            if otool -l "$file" | awk -v most="$MACOSX_DEPLOYMENT_TARGET" '$1 == "minos" && $2 + 0 > most + 0 { found = 1 } END { exit !found }'; then
                echo "build-deps: $file needs a newer macOS than $MACOSX_DEPLOYMENT_TARGET" >&2
                exit 1
            fi
        done
        ;;
    # These use any graphics card through Vulkan, and the best of the processor when there is none.
    x86_64-*-windows-*) download "$ready-win-vulkan-x64.zip" 77549767d85ad0fa04d8c5823394baad7b24ee032e2f444b065c65d51e125a07 llama-server ;;
    x86_64-*-linux-*) download "$ready-ubuntu-vulkan-x64.tar.gz" cf3808175fe69d93f2b5283a9585638603cb61a7b4e6bb7e03fc2f8994ebddd5 llama-server ;;
    aarch64-*-linux-*) download "$ready-ubuntu-vulkan-arm64.tar.gz" fc115b1915440b027e787cbeb323afca71c79f461ac3e264f0df744b0c4f31be llama-server ;;
    *) echo "build-deps: there is no llama-server for $target" >&2; exit 1 ;;
esac

# What draws the window on Linux. macOS and Windows have their own.
if [[ $target == *-linux-* ]]; then
    ready=https://github.com/gfx-rs/wgpu-native/releases/download/v29.0.1.1/wgpu-linux
    case $target in
        x86_64-*) download "$ready-x86_64-release.zip" 95a4d90c071005a98d03eab348beaa6b07e16eb00d1dcdb9f8348f75eb97ec5a wgpu ;;
        *) download "$ready-aarch64-release.zip" 015fcdf1dbae82e614a783cc38017e5399ae0927a889fe9b69c9b664bc61b47a wgpu ;;
    esac
    # Blood looks for it nowhere else. The app gets a copy of its own.
    as_root=$([ "$(id -u)" = 0 ] || echo sudo)
    $as_root mkdir -p /usr/local/include /usr/local/lib
    $as_root cp -R .deps/wgpu/include/webgpu /usr/local/include/
    $as_root cp .deps/wgpu/lib/libwgpu_native.so /usr/local/lib/
    fetch wgpu-native https://github.com/gfx-rs/wgpu-native 6aed50955d934ac36049ba8d002034841633ae02
    rust_licenses .deps/wgpu-native > .deps/wgpu/licenses.txt
fi
