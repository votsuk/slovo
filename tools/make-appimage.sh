#!/bin/bash
# Packs the app into an AppImage: one file for most Linux desktops, which runs without installing.
#
#     tools/make-appimage.sh APP APPIMAGE
set -euo pipefail
app=$1
image=$2
parts=$(cd "$(dirname "$0")/../app/bundle" && pwd)
case $(uname -m) in
    x86_64) hash=2fca8b443c92510f1483a883f60061ad09b46b978b2631c807cd873a47ec260d ;;
    aarch64) hash=00cbdfcf917cc6c0ff6d3347d59e0ca1f7f45a6df1a428a0d6d8a78664d87444 ;;
esac
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

cp -R "$app" "$work/Slovo"
ln -s bin/Slovo "$work/Slovo/AppRun"
cp "$parts/slovo.desktop" "$work/Slovo/"
cp "$parts/AppIcon.png" "$work/Slovo/slovo.png"
ln -s slovo.png "$work/Slovo/.DirIcon"
# The small program that opens the image and starts what is inside.
curl -fsSL -o "$work/runtime" "https://github.com/AppImage/type2-runtime/releases/download/20251108/runtime-$(uname -m)"
echo "$hash  $work/runtime" | sha256sum -c - > /dev/null
mksquashfs "$work/Slovo" "$work/squashfs" -root-owned -noappend -no-progress -comp zstd > /dev/null
cat "$work/runtime" "$work/squashfs" > "$image"
chmod +x "$image"
