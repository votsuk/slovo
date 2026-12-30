# The app as a file to install

`tools/build-deps.sh`, once, and then `tools/make-app.sh` make the app in `.work/`. Inside are the program, its own `llama-server` in `Helpers`, and in `Resources` the fonts, the version and the licenses of everything it is made of. These lie the same way on every system. What people download is made from it:

| System | Made by |
|---|---|
| Mac | `tools/make-dmg.sh .work/Slovo.app VERSION Slovo.dmg` |
| Windows | `installer.iss`, with Inno Setup 6. The command is at its top |
| Linux | `tools/make-appimage.sh .work/Slovo Slovo.AppImage` |

A release gets its version from its tag. An app you built yourself calls itself a development build and cannot look for updates.

| File | What it is |
|---|---|
| `Info.plist` | name, oldest macOS, and the words macOS shows when it asks for the microphone |
| `entitlements.plist` | the microphone, which a signed app must ask for |
| `logo.swift` | the drawing: the book and the word. After changing it, run `swift logo.swift`, then `./icons.sh` |
| `icon.svg` | the app icon, made by `logo.swift` |
| `mark.svg`, `wordmark.svg`, `lockup.svg` | the logo in one color: the book, the word, and both. Made by `logo.swift` |
| `AppIcon.icns`, `AppIcon.ico`, `AppIcon.png` | made by `icons.sh` for macOS, Windows and Linux |
| `installer.iss` | the Windows installer |
| `slovo.desktop` | name and icon for Linux desktops |

The app is dark because `ui.app` opens a dark window. macOS has no `Info.plist` setting that forces it.

## On Windows

Windows 10 or 11 on an Intel or AMD processor. Open the `.exe`. It installs for you alone and asks for no administrator.

1. Because the installer is not signed, Windows may say "Windows protected your PC". Click **More info**, then **Run anyway**.
2. Put the models in `%LOCALAPPDATA%\Slovo\models`. Paste `%LOCALAPPDATA%` into the address bar of the Explorer to get there.
3. If Slovo hears nothing, open Settings, Privacy & security, Microphone, and let desktop apps use it.

To update, open the newer installer. Removing Slovo in Settings, Apps keeps the models and past services.

## On Linux

An Intel or AMD processor, and Ubuntu 22.04, Debian 12, Fedora 36 or newer. Nothing is installed; the AppImage is the app.

1. Make it a program: `chmod +x Slovo-*.AppImage`, or in the file manager under Properties. Then open it.
2. Put the models in `~/.local/share/Slovo/models`.
3. If it says that FUSE is missing, start it with `--appimage-extract-and-run`.

It draws and translates through Vulkan, which needs the driver of the graphics card. Choosing a recording needs `zenity` or `kdialog`; one of them is part of most desktops.

## What to know when starting from Finder

- The working folder is `/` and the `PATH` is only `/usr/bin:/bin:/usr/sbin:/sbin`. The app must find its files by full path.
- The signature changes with every build, so macOS asks for the microphone again after each one. If it does not ask and hears nothing, run `tccutil reset Microphone app.slovo` and open the app again.

## On a Mac

It needs an Apple silicon Mac with macOS 15 or newer and 16 GB of memory, and:

1. **The app**, from the DMG of a release.
2. **The models**, about 5.5 GB, in `~/Library/Application Support/Slovo/models`. The list is in the main README.

A version that is not signed with an Apple Developer ID is blocked the first time:

1. Move the app to Applications and open it. macOS says it could not verify the app. Click **Done**, not Move to Trash.
2. Open System Settings, Privacy & Security, and scroll down to Security. Next to the line about Slovo, click **Open Anyway**. The button is there for about an hour after step 1.
3. Confirm once more and enter the Mac's password. After that the app opens normally.
4. When it asks for the microphone, click **Allow**.

Control-click and Open no longer gets past this since macOS 15. The same in one Terminal command, only for a copy you made yourself:

    xattr -dr com.apple.quarantine "/Applications/Slovo.app"

## Signing for the Mac

With these four secrets in the GitHub repository (Settings, Secrets and variables, Actions), every DMG is signed and notarized, and macOS opens it without the steps above. They need a paid Apple Developer account.

| Secret | What it is |
|---|---|
| `APPLE_CERTIFICATE` | the "Developer ID Application" certificate with its key, exported as a `.p12` without a password, in base64: `base64 -i certificate.p12` |
| `APPLE_NOTARY_KEY` | the text of a `.p8` key from App Store Connect, Users and Access, Integrations |
| `APPLE_NOTARY_KEY_ID` | the ID of that key |
| `APPLE_NOTARY_ISSUER` | the issuer ID on the same page |

Nobody has run this part yet. After adding the secrets, push a dev tag before a stable one. With only some of them set, a release fails and names the missing ones.
