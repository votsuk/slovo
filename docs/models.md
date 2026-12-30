# The models

Slovo comes without models. **Languages** lists them, says which are recommended, and downloads them. `service/catalog.blood` has every link with its size and checksum, each to one exact version, so a file never changes behind a link. None needs an account. The recommended ones may be used and passed on freely; for some of the others the table says what they may not be used for.

A service needs one of each kind.

| Kind | Model | Download | License |
|---|---|---|---|
| Translation | **Hy-MT3 7B** (recommended) | [5.1 GB](https://huggingface.co/tencent/Hy-MT3-7B-GGUF/resolve/4447cb3fa166b0a9b7219fe942a7fa979ac46423/Hy-MT3-7B-Q4_K_M.gguf) | Apache 2.0 |
| | Index-Translate 9B | [5.8 GB](https://huggingface.co/IndexTeam/Index-Translate-9B-GGUF/resolve/645939fbab839a656f1bc39975a872bc8ad749f8/Index-Translate-9B.Q4_K_M.gguf) | Apache 2.0 |
| | Hy-MT3 1.8B | [1.3 GB](https://huggingface.co/tencent/Hy-MT3-1.8B-GGUF/resolve/02969629feae5b30a9c084179517a5de188f8862/Hy-MT3-1.8B-Q4_K_M.gguf) | Apache 2.0 |
| | Hy-MT3 7B Q8 | [8.7 GB](https://huggingface.co/tencent/Hy-MT3-7B-GGUF/resolve/4447cb3fa166b0a9b7219fe942a7fa979ac46423/Hy-MT3-7B-Q8_0.gguf) | Apache 2.0 |
| | Hy-MT3 1.8B Q8 | [1.9 GB](https://huggingface.co/tencent/Hy-MT3-1.8B-GGUF/resolve/02969629feae5b30a9c084179517a5de188f8862/Hy-MT3-1.8B-Q8_0.gguf) | Apache 2.0 |
| Text-to-speech | **Phonon 31M** (recommended), on a Mac | [96 MB](https://github.com/gradium-ai/xn-ptts/releases/download/v0.10.2/phonon-31m-en-coreml.zip) | Apache 2.0 |
| | Phonon 31M, on Windows and Linux | 72 MB: [the model](https://huggingface.co/gradium/phonon-31m-en/tree/a924866d9e6e2ad91fc3c797d3ef28587f021026) and [29 more voices](https://huggingface.co/gradium/phonon-voices/tree/6eb682034a8b7ddf8b0cc14664975b93f1bcb403) | Apache 2.0 |
| Text-to-speech, only on a Mac | Supertonic 3 | [193 MB](https://huggingface.co/audio-cpp/audio.cpp-gguf/resolve/0dc9c9307387635eb7731ae879671026c6994824/Supertonic-3-GGUF/supertonic-3-q8_0.gguf) | OpenRAIL: not for harm, deception and the like, and people have to be told that a machine speaks |
| | Kokoro 82M | [190 MB](https://huggingface.co/audio-cpp/audio.cpp-gguf/resolve/0dc9c9307387635eb7731ae879671026c6994824/Kokoro-82M-GGUF/kokoro-82m-q8_0.gguf) | Apache 2.0 |
| | Pocket TTS | 205 MB: [the model](https://huggingface.co/audio-cpp/audio.cpp-gguf/resolve/0dc9c9307387635eb7731ae879671026c6994824/PocketTTS-GGUF/english/pocket-tts-english-q8_0.gguf) and [12 voices](https://huggingface.co/audio-cpp/audio.cpp-gguf/tree/0dc9c9307387635eb7731ae879671026c6994824/PocketTTS-GGUF/english/embeddings) | CC BY 4.0: name [Kyutai](https://huggingface.co/kyutai/pocket-tts) and [the voices](https://huggingface.co/kyutai/tts-voices) |
| | Chatterbox Turbo | [699 MB](https://huggingface.co/audio-cpp/audio.cpp-gguf/resolve/0dc9c9307387635eb7731ae879671026c6994824/Chatterbox-Turbo-GGUF/chatterbox-turbo-q8_0.gguf) | MIT |
| | Breeze TTS 2 | [3.8 GB](https://huggingface.co/audio-cpp/audio.cpp-gguf/resolve/0dc9c9307387635eb7731ae879671026c6994824/Breeze-TTS-2-GGUF/breeze-tts-2-q4_0.gguf) | [Not for commercial use](https://huggingface.co/BreezeBlue/Breeze-TTS-2/blob/main/LICENSE) |
| | Ming-3.0-tts | [1.7 GB](https://huggingface.co/audio-cpp/Ming-3.0-TTS-0.5B-GGUF/resolve/2eb8d37c7f10672e69c8aa33091baa04c461b66c/ming-3.0-tts-0.5b-q8_0.gguf) | MIT |
| | Magpie TTS | [1.6 GB](https://huggingface.co/audio-cpp/audio.cpp-gguf/resolve/0dc9c9307387635eb7731ae879671026c6994824/MagpieTTS-Multilingual-357M-GGUF/magpie-tts-multilingual-357m-q8_0.gguf) | NVIDIA Open Model License |
| | Fish Audio Drama 3 | [24.6 GB](https://huggingface.co/Jmica/Drama-3-GGUF/resolve/060acc8e5d9e5d16baf647c775dfe1a1438f5f35/drama-3-backbone-8bit-experts-Q4_K_S.gguf) | [Fish Audio Community License](https://huggingface.co/fishaudio/drama-3/blob/main/LICENSE): commercial use only below $500,000 of revenue a year |
| Speech-to-text | GigaAM v4 | [255 MB](https://huggingface.co/handy-computer/gigaam-v4-e2e-rnnt-gguf/resolve/442d9ac7b0e71f6db48ad8021600a51bf48509c8/gigaam-v4-e2e-rnnt-Q8_0.gguf) | MIT |
| | Silero VAD, which hears when someone speaks. Comes with GigaAM | [1 MB](https://huggingface.co/handy-computer/silero-vad-v6.2-gguf/resolve/a9b2d61c20ae4ddf3644edb34969e8185a485448/silero-vad-v6.2-F32.gguf) | MIT |

## How they compare

Measured on a MacBook with an M5 and 16 GB of memory. Other computers are slower or faster, but the order should be the same.

| Translation | Wrong meaning | Small mistakes | Time per phrase | Memory |
|---|---|---|---|---|
| Hy-MT3 7B | 1 of 99 | 8 of 99 | 1.1 s | 5.8 GB |
| Index-Translate 9B | 0 of 99 | 7 of 99 | 1.1 s | 5.9 GB |
| Hy-MT3 1.8B | 10 of 99 | 23 of 99 | 0.3 s | 1.8 GB |
| Hy-MT3 7B Q8 | 1 of 99 | 9 of 99 | 1.5 s | not measured |
| Hy-MT3 1.8B Q8 | 6 of 99 | 15 of 99 | 0.3 s | 2.3 GB |

- The 99 phrases are from real Russian sermons, translated with the app's own prompt and vocabulary at temperature 0. The time is the median for a whole phrase.
- **An AI model judged the mistakes, not a bilingual person.** Differences of one to three phrases are chance, so the 7B and Index are equally good. The 7B is recommended because it is smaller and was used for longer. The app marks a figure as the best only when the difference is clear.
- Both small models get Bible verses wrong. They are for trying the app out, not for a service.

| Text-to-speech | Time per phrase | Listeners' score | Voices | Memory |
|---|---|---|---|---|
| Phonon 31M | 0.1 s | 1106 | 30 | 0.3 GB |
| Supertonic 3 | 0.3 s | not known | 10 | 0.5 GB |
| Kokoro 82M | 0.9 s | 1062 | 14 | 1.0 GB |
| Pocket TTS | 0.8 s | not known | 12 | 0.5 GB |
| Chatterbox Turbo | 4.9 s | not known | 1 | 3.2 GB |
| Breeze TTS 2 | 8.6 s | 1236 | 4 | 4.2 GB |
| Ming-3.0-tts | 12.2 s | 1175 | 4 | 1.6 GB |
| Magpie TTS | 13.1 s | 1060 | 5 | 1.3 GB |
| Fish Audio Drama 3 | not tested | 1285 | 4 | about 28 GB |

- The time is for five seconds of English while Hy-MT3 7B translates without a pause, which is the worst case. Alone they are two to five times as fast. **What needs more than five seconds falls behind**, and Slovo then leaves phrases out.
- The score is from the blind listening tests of [Artificial Analysis](https://artificialanalysis.ai/text-to-speech/arena).
- Each model but Drama read the same 40 lines, with Bible names, verses and numbers, and a speech-to-text model (Parakeet) wrote down what it heard. **No person has listened to all of it.** Phonon, Supertonic, Kokoro, Pocket and Breeze did about equally well. Chatterbox Turbo got the most names wrong. Ming left out words in four lines.
- Most of them read digits badly: Kokoro said "three zero zero zero" for "3,000". So Slovo writes numbers out as words for all but Phonon, which then came out right in Kokoro, Supertonic, Pocket and Chatterbox.
- Supertonic and Pocket left out a word when two very short sentences followed each other, as in "Amen. Hallelujah!". Slovo gives them such sentences one at a time.
- Breeze and Drama have no voices of their own. They imitate four of Phonon's, from the recordings in `app/voices`.
- Drama 3 did not fit into 16 GB. A [smaller copy](https://huggingface.co/pentacoxian-dev/drama3-small-GGUF) spoke four lines without a mistake through the same engine, reading itself from the disk, which took about a minute for each. The 28 GB are an estimate from the size of the file.
- Of Kokoro's voices only the better ones are offered, by the grades of those who made it, and of Pocket's the English ones that may be used for anything. The first start on a computer takes up to ten seconds longer.

## The Bibles

| English Bible | Download | License |
|---|---|---|
| **King James Version** (recommended) | in the app | public domain; in the United Kingdom it belongs to the Crown |
| World English Bible | [12 MB](https://github.com/votsuk/slovo/releases/download/bibles-1/web.txt) | public domain |
| Majority Standard Bible | [12 MB](https://github.com/votsuk/slovo/releases/download/bibles-1/msb.txt) | public domain |

Each file has the Russian Synodal Bible beside it, clause by clause. `docs/design.md` says how a verse is found, and `COPYRIGHT` where the texts are from. Which English words belong to which Russian ones was counted by a program and checked by samples, not read through by a person.

## What was left out

- **Chatterbox**, the larger one, is slower than Chatterbox Turbo: 8.6 s for the five seconds.
- **Hy-MT3 30B-A3B** does not fit into 16 GB, so it could not be tested.
- **TranslateGemma** takes no list of church words.
- **All text-to-speech models but Phonon on Windows and Linux**: their engine is built and tested only for the Mac so far.
- **ElevenLabs** has no model to download. It works only over the internet, and Slovo works without.

## How a download works

One model after the other, in the order they were clicked. What arrived is kept as `.part` beside its place, so a canceled or broken download goes on where it stopped. A file gets its name only when its checksum is right. The start of a service stops the download, and the end lets it go on. A finished model is used at once, unless another one was chosen meanwhile.

To add a model, put it into `service/catalog.blood`, and its line and its figures into `app/state_picker.blood`. A translation model must be a GGUF file that `llama-server` runs with its own chat template. A new text-to-speech model that `audiocpp_server` knows needs an entry in `narrate.Engine`, its voices in `app/state_models.blood`, and its name in `tools/build-deps.sh`.
