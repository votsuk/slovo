#!/bin/bash
# Lets the app that tools/make-app.sh made translate a recording, without a visible window: with its
# own llama-server, fonts and libraries, the real models and a data folder of its own. Afterwards the
# pictures of its window and the translation are in .work/test/.
#
#     tools/test-app.sh MODELS [RECORDING [first|second|models]]
#
# `second` follows `first` and needs a microphone and a loudspeaker. `models` does not look into
# MODELS: it downloads 1.9 GB like somebody who has just installed the app. Mac only, since it also
# tries the voice that only the Mac has.
set -euo pipefail
models=$(cd "$1" && pwd)
recording=${2:-}
part=${3:-first}
cd "$(dirname "$0")/.."
work="$PWD/.work/test"
[ "$part" = second ] || rm -rf "$work"
mkdir -p "$work/pictures" "$work/a home"

if [ -z "$recording" ]; then
    # A minute of Chekhov, read for LibriVox and in the public domain.
    recording="$work/chekhov.mp3"
    curl -fsSL --retry 5 -o "$recording" https://archive.org/download/chelovek_2103_librivox/chelovekvfutliare_00_chekhov_64kb.mp3
fi
case $(uname -s) in
    Darwin) app=.work/Slovo.app/Contents program=MacOS/Slovo data="$work/a home/Library/Application Support/Slovo" ;;
    Linux) app=.work/Slovo program=bin/Slovo data="$work/a home/.local/share/Slovo" ;;
    *) app=.work/Slovo program=bin/Slovo.exe data="$work/a home/Slovo" ;;
esac
rm -rf "$work/the app" && cp -R "$app" "$work/the app"
blood --frozen build --release app.rehearsal.main -o "$work/the app/$program"
native() { cygpath -w "$1" 2>/dev/null || echo "$1"; }
mkdir -p "$data"
[ "$part" = models ] || [ -e "$data/models" ] || case $(uname -s) in
    Darwin | Linux) ln -s "$models" "$data/models" ;;
    *) cmd //c mklink //J "$(native "$data/models")" "$(native "$models")" > /dev/null ;;
esac
if [ "$(uname -s)" = Linux ]; then
    patchelf --set-rpath "\$ORIGIN/../lib" "$work/the app/$program"
    # Answers for the person who is asked for a recording.
    mkdir -p "$work/bin"
    printf '#!/bin/sh\necho "%s"\n' "$recording" > "$work/bin/zenity"
    chmod +x "$work/bin/zenity"
    PATH="$work/bin:$PATH"
fi

status=0
HOME="$work/a home" LOCALAPPDATA=$(native "$work/a home") XDG_DATA_HOME='' \
    "$work/the app/$program" "$part" "$(native "$recording")" "$(native "$work/pictures")" > "$work/log.txt" 2>&1 || status=$?
cat "$work/log.txt"
cat "$data/last-problem.txt" 2>/dev/null || true
cat "$data"/services/*/transcript.md
exit $status
