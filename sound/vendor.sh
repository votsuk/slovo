#!/bin/sh
# Recreates vendor/ from the miniaudio in .deps/ (0.11.26, public domain or MIT-0). Blood compiles
# only C that is inside the package. Pass another folder with miniaudio.h as the first argument if
# it is not in ../.deps.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
deps=${1:-"$here/../.deps/miniaudio"}
mkdir -p "$here/vendor"
cp "$deps/miniaudio.h" "$here/vendor/"
