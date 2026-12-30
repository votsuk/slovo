| System | File | Needs |
|---|---|---|
| Mac | `-mac.dmg` | Apple silicon, macOS 15 or newer, 16 GB of memory |
| Windows | `-windows.exe` | Windows 10 or 11, Intel or AMD processor, a graphics card (8 GB or more recommended) |
| Linux | `-linux.AppImage` | the same card, and Ubuntu 22.04, Debian 12, Fedora 36 or newer |

**Mac.** Open the DMG and drag Slovo to Applications. If macOS says it could not verify the app, which happens with dev versions, click **Done**. Then open System Settings, Privacy & Security, scroll down to Security and click **Open Anyway**.

**Windows.** Open the installer. If Windows says it protected your PC, click **More info**, then **Run anyway**.

**Linux.** Make the file executable (`chmod +x`) and open it.

**Models.** They are 5.5 GB and not included. The README lists them with links, under "Add the models". They go into this folder:

- Mac: `~/Library/Application Support/Slovo/models`
- Windows: `%LOCALAPPDATA%\Slovo\models`
- Linux: `~/.local/share/Slovo/models`

The Windows and Linux versions are new. They have been tried only on test computers without a graphics card, microphone or loudspeaker.
