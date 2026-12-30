#!/bin/bash
# Lets the app that tools/make-app.sh made believe that it is an old version. It must replace itself
# with the newest release on GitHub twice: once with a click on "Restart to update", after which the
# new version must open, and once because it was closed, after which it must not. Nothing is translated.
#
#     tools/test-update.sh
#
# On Windows it uses the real place of the app, so not on a computer where Slovo is installed.
set -euo pipefail
cd "$(dirname "$0")/.."
work="$PWD/.work/update test"
system=$(uname -s)
case $system in
    Darwin) from=.work/Slovo.app app="$work/Slovo.app" inside=/Contents program=MacOS/Slovo ;;
    Linux) from=.work/Slovo app="$work/Slovo" inside='' program=bin/Slovo ;;
    *) from=.work/Slovo app="$(cygpath "$LOCALAPPDATA")/Programs/Slovo" inside='' program=bin/Slovo.exe ;;
esac
rm -rf "$work"
[ ! -e "$app" ] || { echo "test-update: $app is already there" >&2; exit 1; }
mkdir -p "$work"
blood --frozen build --release app.rehearsal.main -o "$work/rehearsal.exe"

native() { cygpath -w "$1" 2>/dev/null || echo "$1"; }
fail() { echo "test-update: $way: $1" >&2; exit 1; }

# Says nothing while the app is being replaced.
version() {
    case $system in
        Linux) (cd "$work" && rm -rf squashfs-root && ./Slovo.AppImage --appimage-extract Resources/version > /dev/null && cat squashfs-root/Resources/version) ;;
        *) cat "$app$inside/Resources/version" ;;
    esac 2> /dev/null || true
}
# The AppImage runs from where it opened itself.
from_image='^/tmp/.mount_Slovo.*/bin/Slovo|^.*/Slovo.AppImage'
is_open() {
    case $system in
        Darwin) pgrep -f "^$app" ;;
        Linux) pgrep -f "$from_image" ;;
        *) tasklist //FI "IMAGENAME eq Slovo.exe" | grep Slovo ;;
    esac > /dev/null
}
close() {
    case $system in
        Darwin) pkill -f "^$app" ;;
        Linux) pkill -f "$from_image" ;;
        *) taskkill //F //IM Slovo.exe > /dev/null ;;
    esac
    sleep 3
}

for way in update quit; do
    rm -rf "$app" "$work/home"
    mkdir -p "${app%/*}" "$work/home"
    cp -R "$from" "$app"
    cp "$work/rehearsal.exe" "$app$inside/$program"
    echo 0.0.1-dev.1 > "$app$inside/Resources/version"
    case $system in
        Darwin) tools/sign-app.sh "$app" - 2> /dev/null ;;
        Linux)
            patchelf --set-rpath "\$ORIGIN/../lib" "$app/$program"
            # What an AppImage tells the program inside.
            export APPDIR="$app" APPIMAGE="$work/Slovo.AppImage"
            rm -f "$APPIMAGE" && touch "$APPIMAGE"
            ;;
        *) touch "$app/unins000.exe" ;;
    esac
    HOME="$work/home" XDG_DATA_HOME='' "$app$inside/$program" $way - "$(native "$work")"
    new=
    for _ in {1..60}; do
        sleep 1
        new=$(version)
        if [ -n "$new" ] && [ "$new" != 0.0.1-dev.1 ]; then break; fi
    done
    [ -n "$new" ] && [ "$new" != 0.0.1-dev.1 ] || fail "it is still the old version"
    # The installer of Windows opens the app only after its last file.
    sleep 15
    if [ $way = update ]; then
        is_open || fail "$new did not open"
        close
    elif is_open; then
        fail "$new opened, although Slovo was closed"
    fi
    echo "test-update: $way: replaced itself with $new"
done

if [ "$system" = Darwin ]; then
    # Other programs remember the first name they see, so the app may never lie anywhere under another.
    register=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
    if $register -dump | grep '^path:' | grep -F "$work" | grep -v 'Slovo.app ('; then fail "macOS knows the app under another name"; fi
fi
