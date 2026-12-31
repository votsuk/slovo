# The app as a file to install

`tools/build-deps.sh`, once, and then `tools/make-app.sh` make the app in `.work/`. Inside are the program, its own `llama-server` and `slovo-listeners` in `Helpers`, on a Mac also `audiocpp_server` for the text-to-speech models but Phonon, and in `Resources` the King James Bible, the fonts, the recordings that some of those imitate, the version and the licenses of everything it is made of. These lie the same way on every system. What people download is made from it:

| System | Made by |
|---|---|
| Mac | `tools/make-dmg.sh .work/Slovo.app VERSION Slovo.dmg` |
| Windows | `installer.iss`, with Inno Setup 6. The command is at its top |
| Linux | `tools/pack-linux.sh .work/Slovo Slovo`, which makes a `.deb`, a `.rpm` and an `.AppImage` |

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
| `nfpm.yaml` | what is in the `.deb` and the `.rpm`, and what they need from the system |

The app is dark because `ui.app` opens a dark window. macOS has no `Info.plist` setting that forces it.

## On Windows

Windows 10 or 11 on an Intel or AMD processor. Open the `.exe`. It installs for you alone and asks for no administrator.

1. Because the installer is not signed, Windows may say "Windows protected your PC". Click **More info**, then **Run anyway**.
2. Open **Languages** in Slovo and download the models. They go into `%LOCALAPPDATA%\Slovo\models`.
3. If Slovo hears nothing, open Settings, Privacy & security, Microphone, and let desktop apps use it.

To update, open the newer installer. Removing Slovo in Settings, Apps keeps the models and past services.

## On Linux

Take the files with `x64` in the name for an Intel or AMD processor. They need Ubuntu 22.04, Debian 12, Fedora 36 or newer. Those with `arm64` are for ARM and need Ubuntu 24.04, Debian 13, Fedora 40 or newer.

| System | Install | Remove |
|---|---|---|
| Ubuntu, Debian, Mint | `sudo apt install ./Slovo-*.deb` | `sudo apt remove slovo` |
| Fedora | `sudo dnf install ./Slovo-*.rpm` | `sudo dnf remove slovo` |
| openSUSE | `sudo zypper --no-gpg-checks install ./Slovo-*.rpm` | `sudo zypper remove slovo` |
| Others | nothing to install: `chmod +x Slovo-*.AppImage`, then open it | delete the file |

Open **Languages** in Slovo and download the models. They go into `~/.local/share/Slovo/models`. They and past services stay when Slovo is removed. To update, install the newer file the same way.

If the AppImage says that FUSE is missing, start it with `--appimage-extract-and-run`.

Slovo draws and translates through Vulkan, which needs the driver of the graphics card. Choosing a recording needs `zenity` or `kdialog`; one of them is part of most desktops.

`tools/test-package.sh` installs a package in an empty container, opens Slovo and removes it again. Every release does that on Ubuntu, Debian and Fedora.

## What to know when starting from Finder

- The working folder is `/` and the `PATH` is only `/usr/bin:/bin:/usr/sbin:/sbin`. The app must find its files by full path.
- The signature changes with every build, so macOS asks for the microphone again after each one. If it does not ask and hears nothing, run `tccutil reset Microphone app.slovo` and open the app again.

## On a Mac

It needs an Apple silicon Mac with macOS 15 or newer and 16 GB of memory, and:

1. **The app**, from the DMG of a release.
2. **The models**, about 5.5 GB, which you choose and download in the app under **Languages**.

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
