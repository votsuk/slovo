#!/bin/bash
# Builds the app into .work/: Slovo.app on a Mac, which opens by double click, and the folder Slovo
# elsewhere. Inside, everything lies in the same place beside the program on every system. Run
# tools/build-deps.sh once before.
#
#     tools/make-app.sh [VERSION]    without VERSION the app calls itself a development build
#
# The models are not put inside: they are gigabytes and change separately.
set -euo pipefail
cd "$(dirname "$0")/.."
version=${1:-}
parts=app/bundle
system=$(uname -s)
mkdir -p .work
# Built beside the old app and swapped in at the end, so a failure never leaves half an app.
work=$(mktemp -d .work/.make-app.XXXXXX)
trap 'rm -rf "$work"' EXIT
case $system in
    Darwin) app="$work/Slovo.app" contents="$work/Slovo.app/Contents" program=MacOS/Slovo ;;
    Linux) app="$work/Slovo" contents="$work/Slovo" program=bin/Slovo ;;
    *) app="$work/Slovo" contents="$work/Slovo" program=bin/Slovo.exe ;;
esac
licenses="$PWD/$contents/Resources/licenses"

mkdir -p "$contents/${program%/*}" "$contents/Helpers" "$licenses"
blood --frozen build --release app.main -o "$contents/$program"
rm -f "$contents/${program%.exe}.pdb"
cp -R app/fonts "$contents/Resources/fonts"
mkdir "$contents/Resources/bibles"
cp bibles/kjv.txt "$contents/Resources/bibles/"
if [ -n "$version" ]; then echo "$version" > "$contents/Resources/version"; fi
cp LICENSE "$licenses/slovo-LICENSE"
cp COPYRIGHT "$licenses/slovo-COPYRIGHT"
cd .deps
for file in transcribe.cpp/{LICENSE,THIRD-PARTY-LICENSES.md,ggml/LICENSE,src/third_party/*/LICENSE} xn-ptts/LICENSE-MIT \
    llama.cpp/{LICENSE,licenses/LICENSE-jsonhpp,vendor/*/LICENSE,vendor/hash/*/LICENSE*}; do
    cp "$file" "$licenses/${file//\//-}"
done
cd ..
cp voice/vendor/licenses.txt "$licenses/rust-libraries.txt"
cp listeners/target/licenses.txt "$licenses/slovo-listeners.txt"
cp "listeners/target/release/slovo-listeners${program##*/Slovo}" "$contents/Helpers/"
blood_home=$(dirname "$(readlink -f "$(command -v blood)")")
[ -f "$blood_home/LICENSE" ] || blood_home=$(dirname "$blood_home")
for file in LICENSE THIRD-PARTY-NOTICES.md UNICODE-LICENSE.txt; do cp "$blood_home/$file" "$licenses/blood-$file"; done
cp app/icons-LICENSE.txt "$licenses/icons-LICENSE.txt"

server=.deps/llama-server
case $system in
    Darwin)
        cp .deps/llama.cpp/build/bin/llama-server .deps/audio.cpp/build/bin/audiocpp_server "$contents/Helpers/"
        # Recordings for the models that imitate one.
        cp -R app/voices "$contents/Resources/voices"
        # A signature takes everything in Helpers for a program, so the words are only linked there.
        cp -R .deps/audio.cpp/build/bin/espeak-ng-data "$contents/Resources/"
        ln -s ../Resources/espeak-ng-data "$contents/Helpers/espeak-ng-data"
        cd .deps
        for file in audio.cpp/{LICENSE,external/{cJSON,cpp-httplib,ggml,libyaml,lz4,sentencepiece,utf8proc}/[Ll][Ii][Cc]*}; do cp "$file" "$licenses/${file//\//-}"; done
        cd ..
        cp .deps/audio.cpp/build/_deps/espeak-static/source/COPYING "$licenses/espeak-ng-COPYING"
        cp "$parts/AppIcon.icns" "$contents/Resources/AppIcon.icns"
        cp "$parts/Info.plist" "$contents/Info.plist"
        if [ -n "$version" ]; then
            plutil -insert CFBundleShortVersionString -string "$version" "$contents/Info.plist"
            # Apple allows only digits and periods here.
            plutil -insert CFBundleVersion -string "${version%%-*}" "$contents/Info.plist"
        fi
        for file in "$contents/$program" "$contents"/Helpers/{llama-server,audiocpp_server,slovo-listeners}; do
            if otool -L "$file" | awk 'NR > 1 && $1 !~ "^(/usr/lib|/System)/" { print; found = 1 } END { exit !found }'; then
                echo "make-app: $file needs a library that other Macs do not have" >&2
                exit 1
            fi
            # Instructions that only the M5 and newer have. An M1 would crash in the middle of a service.
            if otool -tv "$file" | grep -E $'\t(umax|umin|smax|smin|abs|cnt|ctz)\t[wx][0-9]' > "$work/new.txt"; then
                echo "make-app: $file has $(wc -l < "$work/new.txt") instructions that older Macs do not have" >&2
                exit 1
            fi
        done
        tools/sign-app.sh "$app" -
        ;;
    Linux)
        mkdir "$contents/lib"
        cp .deps/wgpu/lib/libwgpu_native.so "$contents/lib/"
        # shellcheck disable=SC2016
        patchelf --set-rpath '$ORIGIN/../lib' "$contents/$program"
        cp .deps/wgpu/licenses.txt "$licenses/wgpu.txt"
        cp $server/llama-server "$contents/Helpers/"
        cp -P $server/lib{ggml,llama,mtmd}*.so* "$contents/Helpers/"
        rm "$contents"/Helpers/{libggml-rpc,libllama-{batched-bench,bench,cli,completion,fit-params,perplexity,quantize}-impl}.so
        # What it needs beyond a plain desktop. Its libraries look beside themselves first.
        for library in libssl.so.3 libcrypto.so.3 libgomp.so.1; do
            cp -L "$(ldconfig -p | awk -v name=$library '$1 == name { print $NF; exit }')" "$contents/Helpers/"
        done
        cp /usr/share/doc/libssl3*/copyright "$licenses/openssl.txt"
        cp /usr/share/doc/libgomp1/copyright "$licenses/libgomp.txt"
        if ldd "$contents/$program" "$contents"/Helpers/{llama-server,slovo-listeners} | grep 'not found'; then
            echo "make-app: a library is missing" >&2
            exit 1
        fi
        # Blood leaves the window out, without a word, when it does not find what draws it.
        if [[ $(ldd "$contents/$program") != *"$PWD/$contents/bin/../lib/libwgpu_native.so"* ]]; then
            echo "make-app: the app has no window" >&2
            exit 1
        fi
        ;;
    *)
        cp $server/{llama-server.exe,llama-server-impl.dll,llama.dll,llama-common.dll,mtmd.dll,libomp.dll,ggml.dll,ggml-base.dll,ggml-vulkan.dll} "$contents/Helpers/"
        cp $server/ggml-cpu-*.dll "$contents/Helpers/"
        cp $server/LICENSE-LLVM-OpenMP "$licenses/llvm-openmp.txt"
        # The C++ runtime, which Windows itself does not have. Microsoft allows it beside a program.
        studio=$("/c/Program Files (x86)/Microsoft Visual Studio/Installer/vswhere.exe" -latest -products '*' -property installationPath | tr -d '\r')
        redist=$(find "$(cygpath "$studio")/VC/Redist/MSVC" -type d -path '*/x64/Microsoft.VC*.CRT' ! -path '*onecore*' | sort -V | tail -1)
        for folder in "${program%/*}" Helpers; do cp "$redist"/{msvcp140,vcruntime140,vcruntime140_1}.dll "$contents/$folder/"; done
        ;;
esac

rm -rf ".work/${app##*/}"
mv "$app" .work/
echo ".work/${app##*/}"
