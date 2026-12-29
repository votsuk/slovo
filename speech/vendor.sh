#!/bin/sh
# Recreates vendor/ from the transcribe.cpp build in .deps/. Blood only links from
# folders inside the package, so the static libraries and headers are copied here.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
deps="$here/../.deps/transcribe.cpp"
rm -rf "$here/vendor"
mkdir -p "$here/vendor/lib" "$here/vendor/include/transcribe"
cp "$deps/include/transcribe.h" "$here/vendor/include/"
cp "$deps/include/transcribe/vad.h" "$here/vendor/include/transcribe/"
cp "$deps/build/src/libtranscribe.a" \
   "$deps/build/ggml/src/libggml.a" \
   "$deps/build/ggml/src/libggml-base.a" \
   "$deps/build/ggml/src/libggml-cpu.a" \
   "$deps/build/ggml/src/ggml-metal/libggml-metal.a" \
   "$here/vendor/lib/"
