#!/bin/bash
# Draws AppIcon.icns (macOS), AppIcon.ico (Windows) and AppIcon.png (Linux) from icon.svg. Run it after
# changing the drawing; the files are kept so that building the app needs no drawing step.
set -euo pipefail
cd "$(dirname "$0")"

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# render SIZE VIEWBOX OUT: small sizes get the simpler book.
render() {
    local pick='/class="small"/d'
    [ "$1" -gt 24 ] || pick='/class="full"/d; s/ display="none"//'
    sed -e "$pick" -e "s/width=\"1024\" height=\"1024\" viewBox=\"[^\"]*\"/width=\"$1\" height=\"$1\" viewBox=\"$2\"/" icon.svg >"$work/icon.svg"
    sips -s format png "$work/icon.svg" --out "$3" >/dev/null
}

mkdir "$work/AppIcon.iconset"
for size in 16 32 128 256 512; do
    render $size "0 0 1024 1024" "$work/AppIcon.iconset/icon_${size}x$size.png"
    render $((size * 2)) "0 0 1024 1024" "$work/AppIcon.iconset/icon_${size}x$size@2x.png"
done
iconutil -c icns "$work/AppIcon.iconset" -o AppIcon.icns

# Windows icons have no margin around the tile, so the drawing is cropped to it.
sizes=(16 20 24 32 40 48 64 256)
for size in "${sizes[@]}"; do
    render "$size" "100 100 824 824" "$work/$size.png"
done
cp "$work/256.png" AppIcon.png
python3 - "$work" "${sizes[@]}" <<'PY'
import struct, sys
work, sizes = sys.argv[1], [int(s) for s in sys.argv[2:]]
images = [open(f"{work}/{s}.png", "rb").read() for s in sizes]
at = 6 + 16 * len(sizes)
with open("AppIcon.ico", "wb") as out:
    out.write(struct.pack("<HHH", 0, 1, len(sizes)))
    for size, image in zip(sizes, images):
        # A width or height of 256 is written as 0.
        out.write(struct.pack("<BBBBHHII", size % 256, size % 256, 0, 0, 1, 32, len(image), at))
        at += len(image)
    out.write(b"".join(images))
PY
