# Slovo

Turns a live Russian sermon into spoken English, on this computer, with no internet connection. It is written in Blood 0.0.26; the models run in native engines. `docs/design.md` explains how it works.

There are two programs: **the app**, a window for the volunteer who runs the service, and the **sermon test**, which plays a recording at real speed and measures what listeners would have heard, and when.

Only macOS on Apple silicon has been tried. The Windows build is untested.

## Use the app

Double-click `Slovo.app`. It needs the models from "Set up" below.

1. **Audio.** Choose the microphone or mixer, the channel the preacher is on, and where the English plays. Use headphones: a loudspeaker near the microphone would be heard and translated again.
2. **Live.** Press **Start**. The first time, macOS asks for the microphone; click Allow. Loading takes up to a minute, and then the words appear as the preacher speaks.
   Keep the lid open and the charger plugged in. A closed lid puts the Mac to sleep, and the service stops with it.
3. During the service, watch the line at the top right, the loudness of the preacher and the messages at the top. The switch beside "English sound" silences the English at once. **Stop** ends the service, and closing the window asks first.

**Vocabulary** holds the church words that are always translated the same way. **History** has every past service, to read again or delete. **Settings** says how long they are kept, 30 days at first, and can clear them all. Whatever is deleted goes to the Trash.

To practice without a preacher, choose a recording in Audio: WAV, MP3 or FLAC, and with `ffmpeg` installed also videos and M4A.

If the app says that the translation stopped by itself, `last-problem.txt` in the folder below says why.

Everything is kept in `~/Library/Application Support/Slovo`: `settings.json`, and one folder in `services/` for each service, with the files described under "Run the sermon test".

## Set up

1. Install Blood 0.0.26, Xcode's command line tools, CMake and Rust, so that `blood`, `cmake` and `cargo` are on the `PATH`.
2. Build the engines. This downloads `transcribe.cpp`, `xn-ptts` and `llama.cpp` at fixed commits, builds them in `.deps/` and copies the libraries into the packages. The first time takes a few minutes.

       tools/build-deps.sh

3. Put these models in one folder, `~/Library/Application Support/Slovo/models`. The tests look there.

   | File or folder | Job |
   |---|---|
   | `silero-vad-v6.2-F32.gguf` | hears when someone speaks |
   | `gigaam-v4-e2e-rnnt-Q8_0.gguf` | writes down the Russian |
   | `Hy-MT3-7B-Q4_K_M.gguf` | translates (5 GB) |
   | `phonon-coreml/phonon-31m-en/` | speaks the English |
   | `Hy-MT3-1.8B-Q4_K_M.gguf` | only for `blood test`; it gets Bible verses wrong |

The tests need the `llama-server` of Homebrew (`brew install llama.cpp`), and the sermon test also takes one from the `PATH`. The app has its own inside.

## Build the app

    tools/make-app.sh

This makes `.work/Slovo.app`. macOS asks for the microphone again after every build. `app/bundle/README.md` explains what is inside and how to bring it to another Mac.

## Release a version

Push a tag. GitHub builds the app and publishes it as a DMG.

    git push origin main
    git tag v0.0.1-dev.1
    git push origin v0.0.1-dev.1

| Tag | Becomes |
|---|---|
| `v0.0.1-dev.1` | a dev version, marked as a pre-release |
| `v0.0.1` | a stable version, marked as the latest |

The tag is the only place where the version is written. Run `blood test` before tagging: GitHub has no models, so it tests only `core`, `app` and `sound`. When a build fails, nothing is published. Fix it and push the next tag.

A stable version must be signed, which needs a paid Apple Developer account. `app/bundle/README.md` says how to set that up. Until then stable tags fail, and dev versions are blocked by macOS until someone clicks Open Anyway.

The button beside the version in the app asks GitHub whether there is a newer one. That works only while the repository is public.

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

The first build downloads `blood-web`. The finished site is `dist/`, for any host that serves files from the root of a domain.

## Check the code

    blood check && blood lint && blood test

The tests need the models and `.work/clip-60s.wav`, a minute of a sermon.

Two more programs check the window, both without showing it:

- `app.pictures.main` draws every screen to PNG files, to compare after a change.
- `app.rehearsal.main` clicks through whole services with a recording and no sound. Give it another `HOME` with a `models` folder, because it changes the settings.

How to call them is at the top of `app/pictures.blood` and `app/rehearsal.blood`.
