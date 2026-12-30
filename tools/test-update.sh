#!/bin/bash
# Lets the app that tools/make-app.sh made believe that it is an old version. It must replace itself
# with the newest release on GitHub, open that and close. Nothing is translated.
#
#     tools/test-update.sh
#
# On Windows it uses the real place of the app, so not on a computer where Slovo is installed.
set -euo pipefail
cd "$(dirname "$0")/.."
work="$PWD/.work/update test"
rm -rf "$work"
mkdir -p "$work/home" "$work/pictures"
native() { cygpath -w "$1" 2>/dev/null || echo "$1"; }
case $(uname -s) in
    Darwin) from=.work/Slovo.app app="$work/Slovo.app" inside=/Contents program=MacOS/Slovo ;;
    Linux) from=.work/Slovo app="$work/Slovo" inside='' program=bin/Slovo ;;
    *) from=.work/Slovo app="$(cygpath "$LOCALAPPDATA")/Programs/Slovo" inside='' program=bin/Slovo.exe ;;
esac
[ ! -e "$app" ] || { echo "test-update: $app is already there" >&2; exit 1; }
mkdir -p "${app%/*}"
cp -R "$from" "$app"
blood --frozen build --release app.rehearsal.main -o "$app$inside/$program"
echo 0.0.1-dev.1 > "$app$inside/Resources/version"
new_version() { cat "$app$inside/Resources/version"; }
case $(uname -s) in
    Darwin) tools/sign-app.sh "$app" - ;;
    Linux)
        patchelf --set-rpath "\$ORIGIN/../lib" "$app/$program"
        # What an AppImage tells the program inside.
        export APPDIR="$app" APPIMAGE="$work/Slovo.AppImage"
        touch "$APPIMAGE"
        new_version() { (cd "$work" && ./Slovo.AppImage --appimage-extract Resources/version > /dev/null && cat squashfs-root/Resources/version); }
        ;;
    *) touch "$app/unins000.exe" ;;
esac

is_open() {
    case $(uname -s) in
        Darwin) pgrep -f "^$app" ;;
        # The AppImage runs from where it opened itself.
        Linux) pgrep -f '^/tmp/.mount_Slovo.*/bin/Slovo|^.*/Slovo.AppImage' ;;
        *) tasklist //FI "IMAGENAME eq Slovo.exe" | grep Slovo ;;
    esac
}
HOME="$work/home" XDG_DATA_HOME='' "$app$inside/$program" update - "$(native "$work/pictures")"
for _ in {1..60}; do
    sleep 1
    if [ "$(new_version)" != 0.0.1-dev.1 ] && is_open; then break; fi
done
version=$(new_version)
[ "$version" != 0.0.1-dev.1 ] || { echo "test-update: it is still the old version" >&2; exit 1; }
sleep 3
is_open || { echo "test-update: $version did not open" >&2; exit 1; }
echo "test-update: replaced itself with $version, which is open"
