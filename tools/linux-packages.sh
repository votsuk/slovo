#!/bin/bash
# Installs what building Slovo needs on Ubuntu 22.04 or newer, apart from Blood and Rust. Built on 22.04, it
# also runs on everything newer. Needs root.
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
# shellcheck disable=SC1091
. /etc/os-release
curl -fsSL https://apt.llvm.org/llvm-snapshot.gpg.key -o /etc/apt/trusted.gpg.d/llvm.asc
echo "deb http://apt.llvm.org/$VERSION_CODENAME/ llvm-toolchain-$VERSION_CODENAME-19 main" > /etc/apt/sources.list.d/llvm.list
apt-get update -q
# The last line is for tests: a graphics card, sound and a screen that are not there.
apt-get install -y -q --no-install-recommends \
    build-essential cmake jq unzip patchelf squashfs-tools clang-19 lld-19 llvm-19 \
    libwayland-dev libxcb1-dev libxcb-randr0-dev libxkbcommon-dev libfreetype-dev libharfbuzz-dev libfontconfig-dev libdbus-1-dev \
    mesa-vulkan-drivers pulseaudio xvfb
