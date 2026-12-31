| System | File | Needs |
|---|---|---|
| Mac | `-mac-arm64.dmg` | Apple silicon, macOS 15 or newer, 16 GB of memory |
| Windows | `-windows-x64.exe` | Windows 10 or 11, Intel or AMD processor, a graphics card (8 GB or more recommended) |
| Ubuntu, Debian, Mint | `-linux-x64.deb` | the same, and Ubuntu 22.04, Debian 12 or newer |
| Fedora, openSUSE | `-linux-x64.rpm` | the same, and Fedora 36 or newer |
| Other Linux | `-linux-x64.AppImage` | the same |
| Linux on ARM | `-linux-arm64`, the same three | Ubuntu 24.04, Debian 13, Fedora 40 or newer, and a graphics card |

**Mac.** Open the DMG and drag Slovo to Applications. If macOS says it could not verify the app, which happens until Slovo is signed, click **Done**. Then open System Settings, Privacy & Security, scroll down to Security and click **Open Anyway**.

**Windows.** Open the installer. If Windows says it protected your PC, click **More info**, then **Run anyway**.

**Linux.** Install it with `sudo apt install ./Slovo-*.deb` or `sudo dnf install ./Slovo-*.rpm`. The AppImage needs no installing: make it executable (`chmod +x`) and open it.

**Updates.** Slovo finds newer versions by itself. Click **Restart to update** at the bottom left, or close Slovo and open it again, best not right before a service: until Slovo is signed, the Mac may ask for the microphone again. The `.deb` and `.rpm` are updated by hand.

**Models.** They are not included. Open **Languages** in Slovo and download a translation model, a text-to-speech model and the speech-to-text model; the recommended ones are 5.5 GB together. Those you already have are found by themselves.

**Phones.** Switch it on in **Listeners**, and people hear and read the English on their own phones: they scan a code and need no app. This sends the English over the internet, so it is off at first.

The Windows and Linux versions are new. They have been tried only on test computers without a graphics card, microphone or loudspeaker.
