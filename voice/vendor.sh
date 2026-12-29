#!/bin/sh
# Recreates vendor/ from the Phonon build in .deps/. Blood links only libraries that are inside
# the package. Pass another xn-ptts checkout as the first argument if it is not in ../.deps.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
deps=${1:-"$here/../.deps/xn-ptts"}
mkdir -p "$here/vendor/include" "$here/vendor/lib"
cp "$deps/ptts-ffi/include/ptts.h" "$here/vendor/include/"
case "$(uname -s)" in
    Darwin | Linux) cp "$deps/target/release/libptts_ffi.a" "$here/vendor/lib/" ;;
    *) cp "$deps/target/release/ptts_ffi.lib" "$here/vendor/lib/" ;; # untested
esac
