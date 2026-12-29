#!/bin/bash
# Packs the app into a DMG. With the Apple secrets in the environment it is signed with the
# Developer ID and notarized; without any it stays ad-hoc signed, which only a dev version may be.
#
#     tools/make-dmg.sh APP VERSION DMG
set -euo pipefail
app=$1
version=$2
dmg=$3
here=$(cd "$(dirname "$0")" && pwd)

missing=()
for name in APPLE_CERTIFICATE APPLE_NOTARY_KEY APPLE_NOTARY_KEY_ID APPLE_NOTARY_ISSUER; do
    [ -n "${!name:-}" ] || missing+=("$name")
done
if [ ${#missing[@]} -eq 4 ] && [[ $version == *-dev.* ]]; then
    signed=false
elif [ ${#missing[@]} -eq 0 ]; then
    signed=true
else
    echo "::error::$version must be signed with a Developer ID. These secrets are not set: ${missing[*]}" >&2
    exit 1
fi

work=$(mktemp -d)
trap 'security delete-keychain "$work/signing.keychain-db" 2>/dev/null || true; rm -rf "$work"' EXIT
if $signed; then
    keychain="$work/signing.keychain-db"
    password=$(uuidgen)
    (umask 077 && printf %s "$APPLE_CERTIFICATE" | base64 -D > "$work/certificate.p12" && printf '%s\n' "$APPLE_NOTARY_KEY" > "$work/key.p8")
    security create-keychain -p "$password" "$keychain"
    security set-keychain-settings -lut 21600 "$keychain"
    security unlock-keychain -p "$password" "$keychain"
    security import "$work/certificate.p12" -k "$keychain" -f pkcs12 -P "" -T /usr/bin/codesign
    security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$password" "$keychain" > /dev/null
    # codesign looks only in the keychains of this list.
    # shellcheck disable=SC2046
    security list-keychains -d user -s "$keychain" $(security list-keychains -d user | tr -d '"')
    identity=$(security find-identity -v -p codesigning "$keychain" | awk '/Developer ID Application/ { print $2; exit }')
    [ -n "$identity" ] || { echo "::error::APPLE_CERTIFICATE holds no Developer ID Application identity" >&2; exit 1; }
    "$here/sign-app.sh" "$app" "$identity"
fi

mkdir "$work/stage"
ditto "$app" "$work/stage/Slovo.app"
ln -s /Applications "$work/stage/Applications"
# On GitHub's Macs this fails now and then with "Resource busy".
for try in 1 2 3 4 5; do
    hdiutil create -volname Slovo -srcfolder "$work/stage" -format UDZO -ov "$dmg" && break
    [ "$try" -lt 5 ] || exit 1
    sleep 10
done

if $signed; then
    codesign --force --timestamp --sign "$identity" "$dmg"
    xcrun notarytool submit "$dmg" --key "$work/key.p8" --key-id "$APPLE_NOTARY_KEY_ID" --issuer "$APPLE_NOTARY_ISSUER" --wait --timeout 45m
    # Fails when Apple refused it.
    xcrun stapler staple "$dmg"
fi
