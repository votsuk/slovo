#!/bin/bash
# Turns the built window into "Slovo.app", which opens by double click.
#
#     tools/make-app.sh BINARY FOLDER
#
# Models and llama-server are not put inside: they are gigabytes and change separately.
set -euo pipefail

if [ $# -ne 2 ]; then
    echo "usage: tools/make-app.sh BINARY FOLDER" >&2
    exit 2
fi
binary=$1
folder=$2
parts=$(cd "$(dirname "$0")/../app/bundle" && pwd)

mkdir -p "$folder"
# Built beside the old app and swapped in at the end, so a failure never leaves half an app.
work=$(mktemp -d "$folder/.make-app.XXXXXX")
trap 'rm -rf "$work"' EXIT
app="$work/Slovo.app"
program="$app/Contents/MacOS/Slovo"
libraries="$app/Contents/Frameworks"

# find_library NAME USER: where USER, a file outside the app, gets the library it calls NAME.
find_library() {
    local here rpath
    here=$(dirname "$2")
    case $1 in
    @rpath/*)
        while read -r rpath; do
            rpath=${rpath/#@loader_path/$here}
            rpath=${rpath/#@executable_path/$(dirname "$binary")}
            if [ -e "$rpath/${1#@rpath/}" ]; then
                echo "$rpath/${1#@rpath/}"
                return
            fi
        done < <(rpaths "$2"; rpaths "$binary")
        ;;
    @loader_path/*) echo "$here/${1#@loader_path/}" ;;
    @executable_path/*) echo "$(dirname "$binary")/${1#@executable_path/}" ;;
    *) echo "$1" ;;
    esac
}

rpaths() {
    otool -l "$1" | awk '$1 == "cmd" { found = $2 == "LC_RPATH" } found && $1 == "path" { sub(/^ *path /, ""); sub(/ \(offset [0-9]+\)$/, ""); print }'
}

# bring_libraries FROM TO: TO is the copy of FROM inside the app. Copies every library it uses that
# macOS does not have, and theirs, and points TO at the copies.
bring_libraries() {
    local from=$1 to=$2 name file source rpath
    while read -r name; do
        case $name in /usr/lib/* | /System/*) continue ;; esac
        file=$(basename "$name")
        if [ ! -e "$libraries/$file" ]; then
            source=$(find_library "$name" "$from")
            if [ ! -e "$source" ]; then
                echo "make-app: $from needs $name, which was not found" >&2
                exit 1
            fi
            mkdir -p "$libraries"
            cp -X "$source" "$libraries/$file"
            chmod 755 "$libraries/$file"
            install_name_tool -id "@rpath/$file" "$libraries/$file"
            bring_libraries "$source" "$libraries/$file"
        fi
        install_name_tool -change "$name" "@rpath/$file" "$to"
    done < <(otool -L "$to" | awk 'NR > 1 { sub(/^\t/, ""); sub(/ \(compatibility.*/, ""); print }')
    # Folders of this Mac must not be searched: another Mac may have a different library there.
    while read -r rpath; do
        install_name_tool -delete_rpath "$rpath" "$to"
    done < <(rpaths "$to")
}

mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp -X "$parts/Info.plist" "$app/Contents/Info.plist"
cp -X "$parts/AppIcon.icns" "$app/Contents/Resources/AppIcon.icns"
cp -RX "$parts/../fonts" "$app/Contents/Resources/fonts"
cp -X "$binary" "$program"
chmod 755 "$program"
bring_libraries "$binary" "$program"
if [ -d "$libraries" ]; then
    install_name_tool -add_rpath "@executable_path/../Frameworks" "$program"
    codesign --force --sign - "$libraries"/*
fi

# "-" is an ad-hoc signature: it needs no Apple account, and Apple silicon runs nothing unsigned.
codesign --force --sign - --entitlements "$parts/entitlements.plist" "$app"
codesign --verify --deep --strict "$app"

rm -rf "$folder/Slovo.app"
mv "$app" "$folder/"
echo "$folder/Slovo.app"
