# The Mac app

    blood build --release app.main -o .work/slovo
    tools/make-app.sh .work/slovo .work

This makes `.work/Slovo.app`. Drag it to Applications.

| File | What it is |
|---|---|
| `Info.plist` | name, version, and the words macOS shows when it asks for the microphone |
| `entitlements.plist` | the microphone, needed if the app is ever signed for distribution |
| `logo.swift` | the drawing: the book and the word. After changing it, run `swift logo.swift`, then `./icons.sh` |
| `icon.svg` | the app icon, made by `logo.swift` |
| `mark.svg`, `wordmark.svg`, `lockup.svg` | the logo in one color: the book, the word, and both. Made by `logo.swift` |
| `AppIcon.icns`, `AppIcon.ico` | made by `icons.sh` for macOS and Windows |

The app is dark because `ui.app` opens a dark window. macOS has no `Info.plist` setting that forces it.

## What to know when starting from Finder

- The working folder is `/` and the `PATH` is only `/usr/bin:/bin:/usr/sbin:/sbin`. The app must find `llama-server` and the models by full path.
- The signature changes with every build, so macOS asks for the microphone again after each one. If it does not ask and hears nothing, run `tccutil reset Microphone app.slovo` and open the app again.

## On a second Mac

It needs an Apple silicon Mac with macOS 15 or newer, and:

1. **The app.** Pack it with `ditto -c -k --keepParent "Slovo.app" Slovo.zip`. Plain copying through some services loses the signature.
2. **The models**, about 5.5 GB, in `~/Library/Application Support/Slovo/models`. The list is in the main README. The 1.8B model is not needed.
3. **`llama-server`**, with `brew install llama.cpp`. Copying the one file is not enough, because it uses other Homebrew libraries.

The app is not signed with an Apple Developer ID, so a copy that was downloaded or sent by AirDrop is blocked the first time:

1. Move the app to Applications and open it. macOS says it could not verify the app. Click **Done**, not Move to Trash.
2. Open System Settings, Privacy & Security, and scroll down to Security. Next to the line about Slovo, click **Open Anyway**. The button is there for about an hour after step 1.
3. Confirm once more and enter the Mac's password. After that the app opens normally.
4. When it asks for the microphone, click **Allow**.

Control-click and Open no longer gets past this since macOS 15. The same in one Terminal command, only for a copy you made yourself:

    xattr -dr com.apple.quarantine "/Applications/Slovo.app"

To remove the warning for everyone, the app must be signed with a Developer ID and notarized, which needs a paid Apple Developer account.
