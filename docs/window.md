# The window

A volunteer runs this during a service. They must see at a glance that it works, and stop or mute the English in one click. It looks like Hex (dark, sidebar, grouped cards, one thing per row) and works the same on macOS, Windows and Linux.

## Packages

| Package | Folder | Holds |
|---|---|---|
| `sound` | `sound/` | Sound devices through miniaudio: list, capture one channel, play |
| `service` | `service/` | The live pipeline, moved out of `trial`. Used by both `trial` and `app` |
| `app` | `app/` | The window: `look` (colors, icons, parts), `state` (what is shown, what a click does), `screens`, `main` |

`core`, `speech`, `voice` and `translate` stay as they are. `trial` keeps its command line and results and becomes a thin user of `service`.

## Contracts

Names and meaning are fixed. `needs`, `fails`, `mut` and `move` may be added as Blood requires.

### sound

    pub struct Device { id: str, name: str, channels: u64, is_default: bool }
    inputs() -> Vec<Device>
    outputs() -> Vec<Device>

    Microphone.open(device_id: str, channel: u64) -> Microphone     // channel counts from 1; "" is the system default
    Microphone.read(mut m, mut into: Vec<f32>)                      // whatever has arrived, 16 kHz mono, never blocks
    Microphone.lost(m) -> bool                                      // unplugged or stopped
    Microphone.close(move m)

    Loudspeaker.open(device_id: str) -> Loudspeaker                 // 24 kHz mono in, played on every channel
    Loudspeaker.play(mut l, samples: [f32])                         // appended to what is waiting
    Loudspeaker.waiting_ms(l) -> u64
    Loudspeaker.set_muted(mut l, muted: bool)                       // quiet at once, time still passes
    Loudspeaker.lost(l) -> bool
    Loudspeaker.close(move l)

    decode(path: str) -> Vec<f32>                                   // WAV, MP3 or FLAC to 16 kHz mono

### service

    pub enum Source { Device { id: str, channel: u64 }, Recording { path: str } }
    pub struct Installation { models: str, server: str, narrator: str, recordings: str, translation: str, speech: str, bible: Option<str>, bibles: str }  // where the files are and which are chosen: find(), missing(voice), voices(), sample(voice, text)
    pub struct Setup { installed: Installation, source, output_id: Option<str>, results_folder: str, glossary: Vec<core.Term>, voice: str }
    pub enum Event {
        Loading { what: str }
        Listening
        Level { peak: f32 }               // about 10 times a second
        Hearing { at_ms, stable, tentative }   // the phrase that is being spoken, about 3 times a second; both empty when it is over
        Heard { id, at_ms, russian }      // a phrase was cut and goes to the translator; its Phrase has the same id
        Phrase { id, at_ms, russian, english, reference, delay_ms, problem: str }   // reference: "John 3:16, KJV" for a verse, "" otherwise
        Spoken { english, samples }       // what phones should play, only with set_phones(true)
        Trouble { about: About, message } // still running, but someone should know
        Solved { about: About }           // a trouble that lasts is over
        Stopped { reason: str }           // "" when asked to stop. Always the last event
    }
    pub enum About { Microphone, Loudspeaker, Listening, Saving, Broken, Restart, Behind }  // all but the last two last until Solved
    pub struct Controls                    // shareable: stop(), set_muted(bool), set_phones(bool)
    run(setup, controls, events: std.sync.Channel<Event>)   // blocks until stopped; the caller gives it a thread

`run` never leaves a `llama-server` behind and never throws past `Stopped`. Results are saved for a live service exactly as they are for the sermon test. `Level` and `Hearing` may be left out when the window is slow, but the newest `Hearing` always arrives, and never one of a phrase after its `Heard`. A lost device is `Trouble` and is opened again when it returns. An engine that fails, or three phrases in a row that came too late or were refused, are `Trouble` (`Broken`) until a phrase is spoken again. A full disk is `Trouble` too, and the service goes on. If it was full from the start, every phrase is written once there is room; if it fills up later, the phrases said until there is room are missing from the files.

### app

    pub enum Screen { Live, Listeners, Audio, Languages, Vocabulary, History, Settings }
    State      // everything shown, no handles or threads
    Msg        // every click and every service.Event
    on(mut s: State, move msg: Msg) -> Vec<Ask>     // pure; Ask is what main must do: Start, Stop, Mute, Phones, Save, ShowFolder, PickRecording, Focus...
    draw(s: State, mut v: ui.View<Msg>)             // pure

Settings live in `~/Library/Application Support/Slovo/settings.json` (`%LOCALAPPDATA%\Slovo` on Windows, `~/.local/share/Slovo` on Linux). A damaged file is kept aside and defaults are used. Services are saved in `services/<date time>/` beside it.

## Screens

- **Live** (opens first). Start/Stop button in the header, and beside it the one thing that matters now: that it translates, or that nobody hears anything. A card with rows: Speaker (level meter and Good / Quiet / No sound), Delay, English sound (mute switch; a click anywhere on the row flips it), Time running. Below it the transcript, newest at the bottom and kept in view unless the user scrolled up: Russian in muted text, English beneath in bright text, and under a verse where it is from. The Russian is there while it is spoken, with the last words dimmer as long as they may still change, and the English comes under it some seconds later. Trouble shows as a colored strip above the card in plain words with what to do, the two most urgent only. What keeps listeners from hearing comes first and cannot be dismissed. Loading shows which model is loading.
- **Listeners.** One switch lets people listen on their phones, off at first and then remembered. Under it is the code they scan, its address and how many listen. The address never changes, so the code can be printed, which opens a page in the browser. The switch says that the English then goes over the internet. While it is on, Live has a row for the phones, and without internet a strip says that they cannot listen. The loudspeaker goes on.
- **Audio.** Input: a device and its channel, or a recording for a rehearsal. English output: a device, or none. A note that a loudspeaker near the microphone will be heard by it, so use headphones.
- **Languages.** From Russian, to English, the voice (ordinary voices only, by name and with their accent, Miles at first; choosing one lets it say "Hi, I'm Alfie." through the English output), and the models. The translation and the text-to-speech model each open a sheet as in Hex: up to three side by side with the recommended one marked, what was measured, and In use, Use, or Download with its size and then its progress. "More models" lists all of them. The speech-to-text model has only one, so it is a plain row. The English Bible opens the same sheet, with John 3:16 in each instead of measurements, and a switch says whether verses are read from it at all. No controls that do nothing.
- **Vocabulary.** The church terms: Russian, English. Add, edit, delete, and restore the originals.
- **History.** Past services by date with length and phrase count. They are a list on the left, and the one that is open shows both transcripts on the right, with buttons to show it in Finder and to delete it. That asks on the page, not in a dialog, because the Trash can give it back.
- **Settings.** How long past services are kept: off, 24 hours, 7 days, 30 days (at first) or forever. Older ones go to the Trash when the app opens, once an hour, and when the period is shortened. A folder that someone renamed stays. With "off", a service is still written while it runs, so that a crash loses nothing, and goes to the Trash when it ends. "Clear history" moves all of them there, after asking.

Every kind of control has one size, as in Hex. Only titles and the English in the transcript are larger than the rest. What is wrong stands out by its color, not by its size, and trouble also gets a strip above the card.

Every screen has the same header, its name with a line under it, and fills the window from edge to edge, as in Hex.

Words on screen are plain, in sentence case, and say what to do. No model names outside Languages, no jargon.

## Safety

- Start is refused, with the reason, when a model is missing.
- During a service models cannot be downloaded, changed or deleted, and a running download waits.
- A model in use cannot be deleted.
- Closing the window while live asks first, then stops the service cleanly.
- A failure in one part never closes the window.
