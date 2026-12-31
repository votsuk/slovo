#!/bin/bash
# Signs Slovo.app from the inside out.
#
#     tools/sign-app.sh APP IDENTITY    IDENTITY "-" is an ad-hoc signature, which needs no Apple account
set -euo pipefail
app=$1
identity=$2
parts=$(cd "$(dirname "$0")/../app/bundle" && pwd)
sign() { codesign --force --options runtime --timestamp --sign "$identity" "$@"; }
sign --identifier app.slovo.llama-server "$app/Contents/Helpers/llama-server"
sign --identifier app.slovo.audiocpp-server "$app/Contents/Helpers/audiocpp_server"
sign --identifier app.slovo.listeners "$app/Contents/Helpers/slovo-listeners"
sign --entitlements "$parts/entitlements.plist" "$app"
codesign --verify --deep --strict "$app"
