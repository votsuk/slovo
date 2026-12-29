#!/bin/bash
# Builds .work/Slovo.app, which opens by double click. Run tools/build-deps.sh once before.
#
#     tools/make-app.sh [VERSION]    without VERSION the app calls itself a development build
#
# The models are not put inside: they are gigabytes and change separately.
set -euo pipefail
cd "$(dirname "$0")/.."
version=${1:-}
parts=app/bundle
mkdir -p .work
# Built beside the old app and swapped in at the end, so a failure never leaves half an app.
work=$(mktemp -d .work/.make-app.XXXXXX)
trap 'rm -rf "$work"' EXIT
app="$work/Slovo.app"
contents="$app/Contents"
licenses="$PWD/$contents/Resources/licenses"

mkdir -p "$contents/MacOS" "$contents/Helpers" "$licenses"
blood --frozen build --release app.main -o "$contents/MacOS/Slovo"
cp -X .deps/llama.cpp/build/bin/llama-server "$contents/Helpers/llama-server"
cp -X "$parts/AppIcon.icns" "$contents/Resources/AppIcon.icns"
cp -RX app/fonts "$contents/Resources/fonts"
cd .deps
for file in transcribe.cpp/{LICENSE,THIRD-PARTY-LICENSES.md,ggml/LICENSE,src/third_party/*/LICENSE} xn-ptts/LICENSE-MIT \
    llama.cpp/{LICENSE,licenses/LICENSE-jsonhpp,vendor/*/LICENSE,vendor/hash/*/LICENSE*}; do
    cp -X "$file" "$licenses/${file//\//-}"
done
cd ..
cp -X voice/vendor/licenses.txt "$licenses/rust-libraries.txt"
blood_home=$(dirname "$(readlink -f "$(command -v blood)")")
for file in LICENSE THIRD-PARTY-NOTICES.md UNICODE-LICENSE.txt; do cp -X "$blood_home/$file" "$licenses/blood-$file"; done
cp -X app/icons-LICENSE.txt "$licenses/icons-LICENSE.txt"
cp -X "$parts/Info.plist" "$contents/Info.plist"
if [ -n "$version" ]; then
    plutil -insert CFBundleShortVersionString -string "$version" "$contents/Info.plist"
    # Apple allows only digits and periods here.
    plutil -insert CFBundleVersion -string "${version%%-*}" "$contents/Info.plist"
fi

for program in "$contents/MacOS/Slovo" "$contents/Helpers/llama-server"; do
    if otool -L "$program" | awk 'NR > 1 && $1 !~ "^(/usr/lib|/System)/" { print; found = 1 } END { exit !found }'; then
        echo "make-app: $program needs a library that other Macs do not have" >&2
        exit 1
    fi
    # Instructions that only the M5 and newer have. An M1 would crash in the middle of a service.
    if otool -tv "$program" | grep -E $'\t(umax|umin|smax|smin|abs|cnt|ctz)\t[wx][0-9]' > "$work/new.txt"; then
        echo "make-app: $program has $(wc -l < "$work/new.txt") instructions that older Macs do not have" >&2
        exit 1
    fi
done

tools/sign-app.sh "$app" -
rm -rf .work/Slovo.app
mv "$app" .work/
echo .work/Slovo.app
