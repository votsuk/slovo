#!/bin/bash
# Installs a .deb or .rpm, opens Slovo on a screen that is not there and removes it again. For a
# container, in which nothing else is installed, so that a forgotten dependency shows:
#
#     docker run --rm -v "$PWD:/slovo:ro" debian:12 /slovo/tools/test-package.sh /slovo/NAME.deb
set -euo pipefail
package=$1
# With only what the package cannot do without. The rest is a screen and a graphics card for the test.
case $package in
    *.deb)
        export DEBIAN_FRONTEND=noninteractive
        apt-get update -qq
        apt-get install -y -qq --no-install-recommends "$package" xvfb x11-utils mesa-vulkan-drivers > /dev/null
        remove=(apt-get remove -y -qq slovo)
        ;;
    *.rpm)
        dnf install -y -q --setopt=install_weak_deps=False "$package" xorg-x11-server-Xvfb xwininfo mesa-vulkan-drivers > /dev/null
        remove=(dnf remove -y -q slovo)
        ;;
esac
/usr/lib/slovo/Helpers/llama-server --version
for file in /usr/share/applications/slovo.desktop /usr/share/icons/hicolor/256x256/apps/slovo.png /usr/lib/slovo/Resources/bibles/kjv.txt; do [ -s $file ]; done

export DISPLAY=:9
Xvfb $DISPLAY -screen 0 1280x900x24 2> /dev/null &
slovo &
window=
for _ in {1..30}; do
    sleep 1
    if window=$(xwininfo -root -tree 2> /dev/null | grep '"Slovo"'); then break; fi
done
[ -n "$window" ] || { echo "test-package: no window opened" >&2; exit 1; }
sleep 5
kill %2 || { echo "test-package: Slovo closed by itself" >&2; exit 1; }
"${remove[@]}" > /dev/null 2>&1
[ ! -e /usr/lib/slovo ] && [ ! -e /usr/bin/slovo ]
# shellcheck disable=SC1091
. /etc/os-release
echo "test-package: ${package##*/} works on $PRETTY_NAME"
