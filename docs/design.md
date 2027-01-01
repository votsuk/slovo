# Slovo: design

Local-first app that turns a live Russian sermon into spoken English. Runs on Windows 11 on Sundays and on an Apple Silicon Mac for development. Written in Blood 0.0.26. Models run in existing native engines behind small C shims.

## Path of one phrase

    audio -> voice detection -> phrase -> Russian text -> English text -> English audio -> listeners

A phrase gets one ID when it is sent to the translator and is never revised after it is spoken.

The English is read while the model writes it. As soon as its first clause is there, that is spoken, and the rest follows when it is complete, back to back. The listeners hear a phrase about half a second earlier for it. Only plain talk goes ahead like this, not a phrase with a verse in it.

## Packages

| Package | Folder | Holds | May use |
|---|---|---|---|
| `core` | `core/` | Every decision: where to cut, which glossary terms apply, which verse is being read, the prompt, output checks, playback timing, delay figures | Nothing. Pure, `caps: []` |
| `speech` | `speech/` | Voice detection and Russian recognition through transcribe.cpp | FFI |
| `voice` | `voice/` | English speech through Phonon | FFI |
| `helper` | `helper/` | A server that runs as a child process, and HTTP calls to it | Net, Process, Clock |
| `translate` | `translate/` | Translation through `llama-server` | `helper` |
| `narrate` | `narrate/` | English speech from the other models, through `audiocpp_server` | `helper`, `voice` |
| `listeners` | `listeners/` | Phones that hear the English, through our own Rust program `slovo-listeners` | `helper` |
| `sound` | `sound/` | Microphones, loudspeakers and sound files through miniaudio | FFI |
| `service` | `service/` | The live pipeline, from a microphone or a recording to the loudspeaker and the saved results | All of the above |
| `app` | `app/` | The window. `docs/window.md` describes it | `service`, `listeners`, `sound`, `voice`, `core`, `ui` |
| `trial` | `trial/` | The sermon test: runs `service` on a recording and prints the figures | `service`, `core`, `voice` |

Engines never import each other. `service` is the only place they meet.

## Contracts

Signatures may gain `needs`/`fails` rows and `mut`/`move` markers as Blood requires. Names and meaning stay as written.

### core

    pub struct Cut { id: u64, start_ms: u64, end_ms: u64 }
    pub struct Cutter            // feed one voice probability per 32 ms frame
    Cutter.new(rules: CutRules) -> Cutter
    Cutter.step(mut c, probability: f32) -> Option<Cut>
    Cutter.finish(mut c) -> Option<Cut>

    pub struct Guess { text: str, start_ms: u64, end_ms: u64 }   // a word as one pass of recognition wrote it
    Agreement.new() -> Agreement                          // for one phrase; after(held, until_ms) begins with held words
    Agreement.cut(mut a, ms)                              // forgets the words before a cut, keeps those after it
    Agreement.hear(mut a, pass: [Guess]) -> Vec<u64>      // where each word ended that is stable from now on
    Agreement.stable(a) -> str                            // only grows
    Agreement.tentative(a) -> str                         // may still change

    pub struct Term { russian: str, english: str }
    matching_terms(glossary, russian_text) -> Vec<Term>   // only terms really present, any inflection

    pub struct Pair { russian: str, english: str }        // a phrase already translated
    messages(russian_text, previous: [Pair], terms: [Term]) -> Vec<Message>   // uses the English of the last two

    pub struct Split { now: str, later: str }
    hold_back(text) -> Split                              // a sentence cut in the middle: what waits for the next phrase
    without_fillers(text) -> str                          // "ну", "да, то есть", little words said twice

    pub enum Verdict { Good, Empty, LeakedPrompt, RepeatsPrevious, TooLong, NotEnglish }
    judge(russian_text, english_text, previous: [Pair]) -> Verdict
    clean(english_text) -> str

    first_clause(written) -> Option<str>                  // of English that is still being written: up to a mark after four words or more
    may_go_ahead(russian_text, clause, previous: [Pair]) -> bool   // nothing in it that `judge` would refuse

    pub struct Slot { start_ms: u64, rate: f32 }
    next_slot(ready_ms, queue_end_ms, speech_ms) -> Slot  // rate 1.0 to 1.2, never overlaps

    pub struct Times { id, spoken_start_ms, spoken_end_ms, heard_ms, translated_ms, voiced_ms, play_start_ms, play_end_ms }
    summary(times: [Times]) -> Summary   // median, p95 and worst delay, and drift across the hour

Delay for a listener is `play_start_ms - spoken_start_ms`. Also report `play_start_ms - spoken_end_ms`.

### speech

    Listener.open(vad_model: str, speech_model: str) -> Listener
    Listener.voice(mut l, samples: [f32]) -> Vec<f32>      // 16 kHz mono in, one probability per 512 samples
    Listener.transcribe(mut l, samples: [f32]) -> Vec<Word>   // Word { text, start_ms, end_ms }
    Listener.close(move l)

### voice

    Speaker.open(model_dir: str, voice: str) -> Speaker
    Speaker.speak(mut s, text: str) -> Vec<f32>             // 24 kHz mono, 0.12 s of silence at the end
    Speaker.close(move s)

### service

Three threads, each owning one engine, joined by bounded channels: `hear` (voice detection, cutting, recognition), `translate_all` and `speak_all`. `hear` never waits for the other two. It recognizes each phrase together with the one before and keeps the words that are new by their times. Held words go out alone after 3 seconds without speech. A phrase that would play 20 seconds after it was spoken is skipped, so an outage ends in what is being said now. A listener that fails is opened again.

`translate_all` may send a phrase twice: first with its first clause alone, then with everything. `speak_all` speaks each part when it comes. Whether the phrase is too late, and how fast it plays, is decided at the first part and holds for the second: otherwise the first part would count as a wait, and the voice would hurry in the middle of a sentence. The phones get each part as it is spoken. The window and the results get the phrase once, when it is complete, with `ahead`, `ahead_ms` and `in_two_parts` in its line of `phrases.jsonl`. Its delay counts to the start of the first part. If the rest is not ready when the first part has been heard, the saved sound has that silence too.

`service` decides when the translation server is started again: after it dies or answers with an error, once per phrase.

While a phrase is open, `hear` also looks at it every 0.32 seconds: it recognizes what there is of it and tells the window the words (`Event.Hearing`). Words that two looks in a row wrote alike are stable, the others may still change. This is for the eye alone. At the cut the phrase is recognized once more, as before, and only that is translated and spoken; the window is told it at once (`Event.Heard`), seconds before its English.

- **A look takes about 36 ms**, 8 and 3 more for every second of sound, so a tenth of the hearing thread's time. A cut can come that much later.
- **A look is left out** when there is less than a second of sound, when hearing is behind the clock, and for four times as long as the last look took. One that fails is left out too; the cut finds out if the engine is broken.
- **Words are matched by their place**, and by their time when a later look writes two of them as one. Matching by time alone changed one stable word in eight.
- **A cut in the middle of speech** looks back for a quiet moment, up to 4 seconds. What was said since then stays on the line as it was. After a cut at a pause the line is only what waits for the rest of its sentence.
- **How soon a word was shown** after it ended is saved with each phrase as `shown_ms`, and the report gives the median and the p90.

### app

Eight threads beside each other, so that the window never waits:

- **The window** (`main`) owns the state, draws it and does what `on` asks for. It sleeps until something happens, and wakes 4 times a second for the clock.
- **Errands** (`behind`) do one thing after the other that takes a while: list devices, look for models, save settings, read and delete files.
- **Conversions** (`behind`) make a WAV of a rehearsal recording that is a video or M4A. An hour of it takes a while, so it has a thread of its own, and it gives up when the app closes or anything else is chosen.
- **Samples** (`behind`) let a voice introduce itself when it is chosen, through a loudspeaker of their own. The next sample, a start or closing the app cuts one off.
- **Downloads** (`downloads`) bring one model after the other. `State` keeps the queue. `docs/models.md` says how they work.
- **Updates** (`updates`) look for a newer version, download it and put it in place.
- **The listeners** (`behind`) are the phones: this holds `slovo-listeners`, hands it every phrase, and starts it again when it breaks.
- **The service** (`behind`) runs one service after the other and keeps the Mac awake meanwhile.

They answer with a `Msg` in one inbox and then post an empty event to the window, which wakes it. When the window closes, `controls.stop()` ends the service, the errands that are left are finished, and only then does the program end.

The Live screen draws the last 200 to 299 lines only. Drawing a thousand takes 18 ms, many times a second.

Under those lines is the Russian whose English is still to come: the phrases that are with the translator, and the one that is being spoken, with the words that may still change dimmer. `ui` gives a text one colour, so that line is drawn dim, and its stable words once more on top; they begin the text, so they break into the same lines. When the English of a phrase comes, the finished line takes the place of its Russian, and nothing above it moves.

### Choosing models

`service/catalog.blood` names every model that can be downloaded, and `Model.id` is also its file or folder. The settings keep the chosen ids; one that is unknown or cannot run here falls back to the recommended model. `service/speaker.blood` hides which engine speaks: Phonon inside the app, or another model in a server beside it, which is started again once when it breaks. `narrate` writes numbers out as words first, because most of those models read digits badly, and brings every answer to 24 kHz. Two of them have no voices of their own and imitate the recordings in `app/voices`, which Phonon spoke.

### listeners

    Broadcast.start(program, folder) -> Broadcast        // folder keeps the key of the address
    Broadcast.say(mut b, words, samples)                 // 24 kHz mono, after everything said before
    Broadcast.hush(mut b)                                // the service is over
    Broadcast.state(mut b) -> State                      // Opening, Open { address, code, listening } or Trouble
    Broadcast.stop(move b)

`slovo-listeners` mixes the phrases into one endless MP3 of 32 kbit/s, serves it with a small page, and makes the page reachable through [OpenTunnel](https://github.com/anomalyco/opentunnel). TLS ends in this program, so the servers of OpenTunnel pass on only encrypted data. It has two ports, both on this computer alone: one for Slovo, and one with nothing but the page, the only one the tunnel leads to.

- **The sound never stops**, also between phrases and services. A phone that is locked would take the page for done.
- **The page keeps one second ready** by filling a `ManagedMediaSource` or `MediaSource` itself. A browser that plays the address by itself was 5.5 seconds behind on an iPhone and 8.5 in Chrome, whatever it was sent at first. Only iPhones before iOS 17 still do that.
- **What is missed is skipped.** Without reception the page puts in silence, and once it is more than three seconds behind it jumps to the end.
- **All that was said can be read**, also by whoever comes later, up to 2000 phrases. A line reaches the page before its sound, with the time until that begins and how long it lasts. The page adds the sound that it keeps ready, and turns the words white as they are heard. Nothing tells when each word is said, so that goes by their length.
- **Sound at 32 kbit/s is 15 MB an hour** for each phone, and the computer sends every phone its own. OpenTunnel allows 256 connections, and a phone with the page in view has two, so it ends at about 128 phones.
- The service sends its phrases as `Event.Spoken`. With `Controls.set_phones` it goes on speaking when the loudspeaker is unplugged. Muting is for the loudspeaker alone.

`node listeners/check.mjs listeners/target/release/slovo-listeners` tries it through the real OpenTunnel with 100 phones, and `.github/workflows/listeners.yml` does so on Windows. `node listeners/trial.mjs PORT RESULTS` plays the results of an earlier service to a real phone.

### The Bible

When the preacher reads or quotes the Synodal Bible, `core.Reader` finds the verse and `translate_all` takes the words of the chosen English Bible instead of asking the model.

- **The data** is one file for each English Bible, made by `tools/make-bibles.py`: a line for every clause, with its place in both Bibles, the Russian and the English. A preacher pauses in the middle of verses, so whole verses would be too coarse.
- **Finding a verse** takes about 0.1 ms. Words are compared without their endings and rare ones count more. A place that the preacher names, and the verse read last, make the verses near them more likely.
- **A phrase may be half verse, half talk.** `core.Piece` tells them apart. Talk goes to the model as always; if its answer is refused, the verse is still spoken.
- **English is spoken in whole clauses.** When the rest of a clause comes in the next phrase, that phrase has nothing left to say. It is saved with the problem `SAID_BEFORE` and counts as spoken.
- **Numbers differ.** Most Psalms have another number in the Synodal Bible. "Псалом 22" is given to the model as Psalm 23 when the phrase names the book.
- `core.aloud` changes only what the voice gets, because it reads "LORD" and "shewbread" wrong. The screen and the files keep the words of the edition.
- Without its file the chosen Bible falls back to the King James Version, which comes with the app.

Two passages that are almost the same, as in the Gospels, can be mistaken for each other when the preacher does not name the place. Only the public-domain Bibles are offered: the publishers of the NIV, NKJV and ESV do not allow this use without an agreement.

### translate

    Translator.start(server_path: str, model: str, port: u16) -> Translator   // waits until healthy
    Translator.translate(t, messages, each) -> str                            // `each` gets the English as it is written, a few letters at a time
    Translator.stop(move t)                                                    // never leaves a child behind

The server is asked with `"stream": true` and answers with one event for every few letters. What `each` gets is unchecked. Only the returned text is a whole answer: the model ended it itself (`.CutOff` otherwise), within 15 seconds (`.TimedOut`). `helper.Server.post_events` reads such an answer.

## Rules learned from the first model runs

- Send a glossary term only when its Russian form is in the phrase. A fixed glossary turned "the rejoicing of the morning stars" into "congregational singing of the morning stars".
- Check every translation against the previous ones. The 1.8B model repeated an earlier Bible verse instead of translating Romans 15:5.
- Prompt labels such as `[Source Text]` can leak into the output. Never speak them.
- A failed check retries once without context. If that fails too, the phrase is skipped and logged. Silence is better than a wrong verse.
- A first clause is checked like a whole translation before it is spoken ahead, and the whole is checked again when it is there. A clause that passes promises nothing about the rest. If the whole is refused after its first clause was spoken, the rest is left out and nothing is asked again: what was heard cannot be replaced. The phrase is saved with the English that was heard, the verdict and the refused answer, and it does not become context for the next phrases. In a sermon of 502 phrases no answer was refused, so this is rare.

- Phrase length decides the delay, and one long phrase also holds up the next ones. On the same 10 minutes, a limit of 12 seconds gave a typical delay of 11.7 seconds and a limit of 8 gave 9.2. Reaching 6 needs about 5 seconds, which cuts half of all phrases in fluent speech.
- The recognizer writes no full stop where a sentence was cut. Carrying the unfinished clause over keeps verses whole: "so that you with one voice may glorify God", not "They glorified God".
- A cut in fluent speech damages the words beside it: "воспевая" became "воспеваю", which changed Colossians 3:16. Hearing the phrase before as well repairs that and costs about 0.1 seconds.
- While a phrase is still being spoken, the recognizer ends four in ten of its attempts with a full stop, even after half a word: "со вся." before "со всякою". A mark after the last word says only that the sound ends there.
- Two attempts agree on a word when it is compared without marks and capitals. Compared with them, words waited seconds, because "церкви" and "Церкви." take turns. One word in fifty that two attempts agreed on is still heard differently at the cut.
- A tenth of a second of sound was recognized as "See.". Less than a second is not worth recognizing.
- `llama-server` keeps old prompts in up to 8 GB of memory unless it gets `--cache-ram 0`.
- Metal can run out of memory while the server keeps running; only a new server helps.

## Pass targets for the sermon test

- At least 90% of phrases keep their meaning and none has a serious doctrinal error, judged by a bilingual person.
- Typical delay is 6 seconds or less and does not grow over the recording.
