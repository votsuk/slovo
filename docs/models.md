# The models

Slovo comes without models. **Languages** lists them, says which are recommended, and downloads them. `service/catalog.blood` has every link with its size and checksum, each to one exact version, so a file never changes behind a link. All of them may be used and passed on freely; none needs an account.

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
| | Kokoro 82M, only on a Mac | [190 MB](https://huggingface.co/audio-cpp/audio.cpp-gguf/resolve/0dc9c9307387635eb7731ae879671026c6994824/Kokoro-82M-GGUF/kokoro-82m-q8_0.gguf) | Apache 2.0 |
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
| Kokoro 82M | 0.4 s | 1062 | 14 | 1.0 GB |

- The time is for five seconds of English. While a phrase is being translated, Kokoro needs about 1 s.
- The score is from the blind listening tests of [Artificial Analysis](https://artificialanalysis.ai/text-to-speech/arena).
- Of Kokoro's voices only the better ones are offered, by the grades of those who made it. The first start on a computer takes about 7 s longer.

## What was left out

- **Ming-3.0-tts** sounds more natural, but beside the translation it takes 2.3 seconds for each second of English, so listeners would fall further and further behind.
- **Hy-MT3 30B-A3B** does not fit into 16 GB, so it could not be tested.
- **TranslateGemma** takes no list of church words.
- **Kokoro on Windows and Linux**: its engine is built and tested only for the Mac so far.

## How a download works

One model after the other, in the order they were clicked. What arrived is kept as `.part` beside its place, so a canceled or broken download goes on where it stopped. A file gets its name only when its checksum is right. The start of a service stops the download, and the end lets it go on. A finished model is used at once, unless another one was chosen meanwhile.

To add a model, put it into `service/catalog.blood`, and its line and its figures into `app/state_picker.blood`. A translation model must be a GGUF file that `llama-server` runs with its own chat template. A new text-to-speech model needs an engine in `service/speaker.blood`.
