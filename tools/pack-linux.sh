#!/bin/bash
# Packs the app for Linux in three ways: NAME.deb for Ubuntu and Debian, NAME.rpm for Fedora and
# openSUSE, and NAME.AppImage, one file for all others, which runs without installing.
#
#     tools/pack-linux.sh APP NAME
set -euo pipefail
app=$1
name=$2
parts=$(cd "$(dirname "$0")/../app/bundle" && pwd)
case $(uname -m) in
    x86_64)
        runtime_hash=2fca8b443c92510f1483a883f60061ad09b46b978b2631c807cd873a47ec260d
        nfpm=Linux_x86_64 nfpm_hash=6d7f9a28b2f397934403950fcbba83f598b08d02edbe79a0815b3b4897341750 ARCH=amd64 ;;
    aarch64)
        runtime_hash=00cbdfcf917cc6c0ff6d3347d59e0ca1f7f45a6df1a428a0d6d8a78664d87444
        nfpm=Linux_arm64 nfpm_hash=a9a75213763783b7669719e505474c748c5ad7dc66591a195619deb50f85c2f4 ARCH=arm64 ;;
esac
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# get URL SHA256 FILE
get() {
    curl -fsSL -o "$3" "$1"
    echo "$2  $3" | sha256sum -c - > /dev/null
}

cp -R "$app" "$work/Slovo"
get "https://github.com/goreleaser/nfpm/releases/download/v2.48.0/nfpm_2.48.0_$nfpm.tar.gz" "$nfpm_hash" "$work/nfpm.tgz"
tar -xzf "$work/nfpm.tgz" -C "$work" nfpm
VERSION=$(cat "$app/Resources/version")
# The oldest C library that everything inside can use, so that an older Linux refuses the package.
GLIBC=$({ find "$app" -type f -exec objdump -T {} + 2> /dev/null || true; } | grep -oE 'GLIBC_[0-9.]+' | sort -Vu | tail -1 | cut -d _ -f 2)
export ARCH VERSION GLIBC PARTS="$parts"
for kind in deb rpm; do
    (cd "$work" && ./nfpm package --config "$parts/nfpm.yaml" --packager $kind --target "package.$kind")
    mv "$work/package.$kind" "$name.$kind"
done

ln -s bin/Slovo "$work/Slovo/AppRun"
cp "$parts/slovo.desktop" "$work/Slovo/"
cp "$parts/AppIcon.png" "$work/Slovo/slovo.png"
ln -s slovo.png "$work/Slovo/.DirIcon"
# The small program that opens the image and starts what is inside.
get "https://github.com/AppImage/type2-runtime/releases/download/20251108/runtime-$(uname -m)" "$runtime_hash" "$work/runtime"
mksquashfs "$work/Slovo" "$work/squashfs" -root-owned -noappend -no-progress -comp zstd > /dev/null
cat "$work/runtime" "$work/squashfs" > "$name.AppImage"
chmod +x "$name.AppImage"
