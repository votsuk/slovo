# Slovo

Turns a live Russian sermon into spoken English, on this computer, with no internet connection. Only updates, the download of the models and listening on phones need one. It is written in Blood 0.0.26; the models run in native engines. `docs/design.md` explains how it works.

There are two programs: **the app**, a window for the volunteer who runs the service, and the **sermon test**, which plays a recording at real speed and measures what listeners would have heard, and when.

It runs on macOS, Windows and Linux. Real services have only been tried on a Mac. On Windows and Linux, GitHub's computers translate a recording before every release, but they have no graphics card, microphone or loudspeaker.

## Install the app

Download it from the releases of this repository. `app/bundle/README.md` has the steps for each system, with what to click when the system warns about it. Then add the models, see below.

| System | File | Needs |
|---|---|---|
| Mac | `Slovo-…-mac-arm64.dmg` | Apple silicon, macOS 15 or newer, 16 GB of memory |
| Windows | `Slovo-…-windows-x64.exe` | Windows 10 or 11, an Intel or AMD processor, a graphics card |
| Linux | `Slovo-…-linux-x64`: `.deb` for Ubuntu and Debian, `.rpm` for Fedora and openSUSE, `.AppImage` for others | the same, and Ubuntu 22.04, Debian 12, Fedora 36 or newer |
| Linux on ARM | `Slovo-…-linux-arm64`, the same three | Ubuntu 24.04, Debian 13, Fedora 40 or newer, and a graphics card |

The recommended translation model takes about 6 GB of the graphics card's memory, so the card should have at least 8 GB, such as an NVIDIA RTX 3060 or the 8 GB version of the RTX 3050. The RTX 3050 with 6 GB is too small for all of it. That is an estimate: in [public tests](https://github.com/ggml-org/llama.cpp/discussions/10879) of a similar model an RTX 3060 writes about twice as fast as a [MacBook with an M5](https://github.com/ggml-org/llama.cpp/discussions/4167), but Slovo itself has not been tried on one. Without a card the app works, but most phrases come too late.

## Use the app

Open Slovo. The first time it asks for its models, see "Add the models" below.

1. **Audio.** Choose the microphone or mixer, the channel the preacher is on, and where the English plays. Use headphones: a loudspeaker near the microphone would be heard and translated again.
2. **Live.** Press **Start**. The first time, a Mac asks for the microphone; click Allow. Loading takes up to a minute, and then the words appear as the preacher speaks.
   Keep the lid open and the charger plugged in. A closed lid puts the computer to sleep, and the service stops with it.
3. During the service, watch the line at the top right, the loudness of the preacher and the messages at the top. The switch beside "English sound" silences the English at once. **Stop** ends the service, and closing the window asks first.

**Vocabulary** holds the church words that are always translated the same way. **History** has every past service, to read again or delete. **Settings** says how long they are kept, 30 days at first, and can clear them all. Whatever is deleted goes to the Trash or the Recycle Bin.

To practice without a preacher, choose a recording in Audio: WAV, MP3 or FLAC, and with `ffmpeg` installed also videos and M4A.

If the app says that the translation stopped by itself, `last-problem.txt` in the folder below says why.

When the preacher reads from the Russian Synodal Bible, listeners hear the same verse from a published English Bible and not a translation of it. The King James Version is in the app. Two in modern English can be downloaded under **Languages**, where this can also be switched off.

Everything is kept in one folder: `settings.json`, the models, and in `services/` one folder for each service, with the files described under "Run the sermon test".

| System | Folder |
|---|---|
| Mac | `~/Library/Application Support/Slovo` |
| Windows | `%LOCALAPPDATA%\Slovo` |
| Linux | `~/.local/share/Slovo` |

## Add the models

Slovo comes without models, because they are large and you choose which to use. Open **Languages** and download one of each:

1. **Translation model.** Hy-MT3 7B is recommended (5.1 GB). The window compares it with the others.
2. **Text-to-speech model.** Phonon 31M is recommended (96 MB). On a Mac there are eight more, with other voices. The window says which of them are too large or too slow for a service.
3. **Speech-to-text model.** GigaAM v4 is the only one (256 MB). It writes down the Russian.

A download may be canceled and goes on later where it stopped. A model is used as soon as it is there. **Change** switches between those you have, and the bin moves one that is not in use to the Trash. During a service nothing can be changed, and downloads wait.

`docs/models.md` has all links, and how the models were compared.

For a computer without internet, get them on another one. With this repository there, this downloads and checks the recommended ones for the system it runs on. Copy the folder to `models` in the one above.

    tools/get-models.sh models

The World English Bible and the Majority Standard Bible (12 MB each) are chosen there too. The King James Version is already in the app.

More [voices](https://huggingface.co/gradium/phonon-voices/tree/main) for Phonon go into the folder `voices` beside it.

## Let people listen on their phones

Switch it on in **Listeners**. The first time it takes about a minute to get an address. People scan the code, tap Listen and put on headphones, without an app and without the Wi-Fi of the church. They can lock the phone. Everything said so far can be read there too, and the words being spoken are white. The code stays the same, so it can be printed once.

The computer needs the internet for this, and so do the phones. Only the English leaves the computer. It goes through [OpenTunnel](https://github.com/anomalyco/opentunnel), encrypted all the way to the phone, but whoever has the code can listen. An hour takes about 15 MB on each phone, and 100 phones need about 3 Mbit/s of upload. Without internet the loudspeaker goes on as before.

## Set up for building

1. Install Blood 0.0.26, CMake and Rust, so that `blood`, `cmake` and `cargo` are on the `PATH`. Also:
   - Mac: Xcode's command line tools.
   - Windows: Visual Studio with C++, LLVM 16 or newer, `jq`, and Git, whose Git Bash runs the scripts in `tools/`.
   - Linux: `sudo tools/linux-packages.sh` on Ubuntu, and `/usr/lib/llvm-19/bin` on the `PATH`.
2. Build the engines. This downloads `transcribe.cpp`, `xn-ptts`, `llama.cpp` and, on a Mac, `audio.cpp` at fixed versions, builds them in `.deps/` and copies the libraries into the packages. It also builds `listeners/`. On Windows and Linux it takes the finished `llama-server` of llama.cpp, which uses any graphics card through Vulkan. The first time takes a few minutes.

       tools/build-deps.sh

3. Add the models, see above. `blood test` also wants Hy-MT3 1.8B, and tests the other text-to-speech models that are there.

The tests need the `llama-server` of Homebrew (`brew install llama.cpp`), and the sermon test also takes one from the `PATH`. The app has its own inside.

## Build the app

    tools/make-app.sh

This makes `.work/Slovo.app` on a Mac and the folder `.work/Slovo` elsewhere. macOS asks for the microphone again after every build. `app/bundle/README.md` explains what is inside and how it becomes a DMG, an installer or a Linux package.

To let it translate a minute of a public-domain recording, with pictures of its window in `.work/test/`:

    tools/test-app.sh FOLDER_OF_THE_MODELS

With `RECORDING models` behind it, it starts without any and downloads 1.9 GB like somebody who has just installed the app.

## Release a version

Push a tag. GitHub builds the app for every system and publishes them together.

    git push origin main
    git tag v0.0.1-dev.1
    git push origin v0.0.1-dev.1

| Tag | Becomes |
|---|---|
| `v0.0.1-dev.1` | a dev version, marked as a pre-release |
| `v0.0.1` | a stable version, marked as the latest |

The files of the two Bibles to download are in a release of their own, `bibles-1`, which stays as it is: the app knows their checksums. The notes must say where the texts are from and name the license, as in `COPYRIGHT`. Files that differ get a new release and new lines in `service/catalog.blood`. It is marked as a pre-release, so that GitHub never calls it the latest version of Slovo.

    python3 -I tools/make-bibles.py .work/bible-sources .work/bibles
    gh release create bibles-1 .work/bibles/web.txt .work/bibles/msb.txt --prerelease --title "Bibles for Slovo" --notes-file .work/bibles/notes.md

The tag is the only place where the version is written. Run `blood test` before tagging: GitHub tests only `core`, `app` and `sound`, and on Windows and Linux one recording with the small translation model. There an old version must also update itself to the newest one that is published. The pictures of the window are among the artifacts of the run. When one system fails, nothing is published. Fix it and push the next tag. When GitHub has no Mac free, which happens often, `.github/workflows/rerun.yml` asks again until there is one.

No version is signed yet, which needs a paid Apple Developer account. `app/bundle/README.md` says how to set that up. Until then macOS blocks Slovo until someone clicks Open Anyway. The Windows installer is never signed, so Windows warns about it too.

## Updates

Slovo asks GitHub for a newer version when it opens and once an hour, but never during a service. It downloads it, compares it with the checksum that GitHub has, and shows **Restart to update** at the bottom of the sidebar. Whoever does not click it gets the new version by closing Slovo. Nothing about the services is sent, and without internet nothing happens. Dev versions hear of dev and stable versions, stable versions only of stable ones.

This works on a Mac, on Windows and with the AppImage. A `.deb` or `.rpm` needs an administrator, so there the button is **Download**. It opens the page of the release, and so it does wherever the app may not replace itself.

Two things must stay as they are, or older versions find no update: the repository is public, and the files keep the names that `.github/workflows/release.yml` gives them.

After `tools/make-app.sh`, this lets an old version update itself to the newest release, once with the button and once by closing, also on Windows and Linux:

    tools/test-update.sh

## Run the sermon test

The recording must be a 16 kHz mono 16-bit WAV:

    ffmpeg -i sermon.mp3 -ar 16000 -ac 1 -c:a pcm_s16le sermon.wav

Then build and run. Arguments: recording, output folder, translation model and, if you like, how many seconds to play.

    blood build trial.main -o sermon-test
    ./sermon-test sermon.wav results "$HOME/Library/Application Support/Slovo/models/Hy-MT3-7B-Q4_K_M.gguf" 600

It takes as long as the recording. The first start after a build is about 10 seconds slower. Close other programs that use a lot of memory or the graphics chip. Results are saved after every phrase, and Ctrl-C stops the translation server too.

| Result | What it is |
|---|---|
| `transcript.md` | Russian and English side by side, with a column for a bilingual reviewer |
| `english.wav` | the English, lined up with the start of the recording |
| `phrases.jsonl` | every phrase with all its times, for finding out what went wrong |
| `summary.json` | delays, skipped phrases and what each step costs |

To hear both at once, the preacher on the left and the English on the right:

    ffmpeg -i sermon.wav -i results/english.wav -filter_complex "[0]aresample=24000,aformat=channel_layouts=mono[a];[1]aformat=channel_layouts=mono[b];[a][b]join=inputs=2:channel_layout=stereo" both.wav

## Build the website

The page about Slovo is in `site/`, a workspace of its own. Its words are in `page.blood`, its look in `styles.css` and its sample player in `player.js`. `sample.mp3` is one phrase cut from a run of the sermon test: Russian read by a voice made with Qwen3-TTS VoiceDesign (Apache 2.0), and Slovo's English in the voice Miles.

    cd site
    blood run
    python3 -m http.server 4173 --directory dist

The first build downloads `blood-web`. The finished site is `dist/`, for any host that serves files from the root of a domain. It is committed, because Cloudflare publishes it as it is and does not build it: after a change, run `blood run` and commit `dist/` too.

## Check the code

    blood check && blood lint && blood test

The tests need the models and `.work/clip-60s.wav`, a minute of a sermon. With the models they run only on a Mac; elsewhere use `blood test core app sound`.

Two more programs check the window, both without showing it:

- `app.pictures.main` draws every screen to PNG files, to compare after a change.
- `app.rehearsal.main` clicks through whole services with a recording and no sound. Give it another `HOME` with a `models` folder, because it changes the settings. `tools/test-app.sh` does that.

How to call them is at the top of `app/pictures.blood` and `app/rehearsal.blood`.

## License

Slovo is free software under the GNU General Public License, version 3 or any later version; the text is in `LICENSE`. You may use, change and share it, also for money. Whoever shares it, changed or not, must pass on the source code under the same license.

`COPYRIGHT` has the notice, one additional permission, which lets the Windows installer include Microsoft's C++ runtime, and the parts that others wrote. The models are not part of Slovo and have licenses of their own.
