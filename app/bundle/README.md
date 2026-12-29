# The Mac app

`tools/build-deps.sh`, once, and then `tools/make-app.sh` make `.work/Slovo.app`. Drag it to Applications. Inside are the program, its own `llama-server` in `Contents/Helpers`, the fonts and the licenses of everything it is made of.

A release gets its version from its tag. An app you built yourself calls itself a development build and cannot look for updates.

| File | What it is |
|---|---|
| `Info.plist` | name, oldest macOS, and the words macOS shows when it asks for the microphone |
| `entitlements.plist` | the microphone, which a signed app must ask for |
| `logo.swift` | the drawing: the book and the word. After changing it, run `swift logo.swift`, then `./icons.sh` |
| `icon.svg` | the app icon, made by `logo.swift` |
| `mark.svg`, `wordmark.svg`, `lockup.svg` | the logo in one color: the book, the word, and both. Made by `logo.swift` |
| `AppIcon.icns`, `AppIcon.ico` | made by `icons.sh` for macOS and Windows |

The app is dark because `ui.app` opens a dark window. macOS has no `Info.plist` setting that forces it.

## What to know when starting from Finder

- The working folder is `/` and the `PATH` is only `/usr/bin:/bin:/usr/sbin:/sbin`. The app must find its files by full path.
- The signature changes with every build, so macOS asks for the microphone again after each one. If it does not ask and hears nothing, run `tccutil reset Microphone app.slovo` and open the app again.

## On a second Mac

It needs an Apple silicon Mac with macOS 15 or newer and 16 GB of memory, and:

1. **The app**, from the DMG of a release. To make a DMG of your own build: `tools/make-dmg.sh .work/Slovo.app 0.0.1-dev.1 Slovo.dmg`.
2. **The models**, about 5.5 GB, in `~/Library/Application Support/Slovo/models`. The list is in the main README. The 1.8B model is not needed.

A version that is not signed with an Apple Developer ID is blocked the first time:

1. Move the app to Applications and open it. macOS says it could not verify the app. Click **Done**, not Move to Trash.
2. Open System Settings, Privacy & Security, and scroll down to Security. Next to the line about Slovo, click **Open Anyway**. The button is there for about an hour after step 1.
3. Confirm once more and enter the Mac's password. After that the app opens normally.
4. When it asks for the microphone, click **Allow**.

Control-click and Open no longer gets past this since macOS 15. The same in one Terminal command, only for a copy you made yourself:

    xattr -dr com.apple.quarantine "/Applications/Slovo.app"

## Signing

With these four secrets in the GitHub repository (Settings, Secrets and variables, Actions), every release is signed and notarized, and macOS opens it without the steps above. They need a paid Apple Developer account.

| Secret | What it is |
|---|---|
| `APPLE_CERTIFICATE` | the "Developer ID Application" certificate with its key, exported as a `.p12` without a password, in base64: `base64 -i certificate.p12` |
| `APPLE_NOTARY_KEY` | the text of a `.p8` key from App Store Connect, Users and Access, Integrations |
| `APPLE_NOTARY_KEY_ID` | the ID of that key |
| `APPLE_NOTARY_ISSUER` | the issuer ID on the same page |

Nobody has run this part yet. After adding the secrets, push a dev tag before a stable one. With only some of them set, a release fails and names the missing ones.
