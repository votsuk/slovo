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
for library in src/transcribe ggml/src/ggml ggml/src/ggml-base ggml/src/ggml-cpu ggml/src/ggml-metal/ggml-metal; do
    folder="$deps/build/${library%/*}" name=${library##*/}
    case "$(uname -s) $name" in
        Darwin*) cp "$folder/lib$name.a" "$here/vendor/lib/" ;;
        *ggml-metal) ;;
        Linux*) cp "$folder/lib$name.a" "$here/vendor/lib/" ;;
        *) cp "$folder/Release/$name.lib" "$here/vendor/lib/" ;;
    esac
done
