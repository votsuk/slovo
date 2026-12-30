#!/bin/bash
# Downloads the models this computer needs, 5.5 GB, from those who made them. What is there already
# is kept, and what is damaged or half there is downloaded again.
#
#     tools/get-models.sh FOLDER [small]    small: the 1.8B translation model, for tests, under the name of the 7B
set -euo pipefail
folder=$1
size=${2:-}
hub=https://huggingface.co

# get URL SHA256 FILE
get() {
    local file="$folder/$3"
    if [ -f "$file" ] && echo "$2  $file" | sha256sum -c - > /dev/null 2>&1; then return; fi
    echo "$3"
    mkdir -p "$(dirname "$file")"
    curl -fSL --retry 5 --no-progress-meter -o "$file.part" "$1"
    echo "$2  $file.part" | sha256sum -c - > /dev/null
    mv "$file.part" "$file"
}

get $hub/handy-computer/silero-vad-v6.2-gguf/resolve/a9b2d61c20ae4ddf3644edb34969e8185a485448/silero-vad-v6.2-F32.gguf \
    0d871a800c420fdd5d1b17a3aea4296d1c39608f0ff4a9295eb76457eb1c88e6 silero-vad-v6.2-F32.gguf
get $hub/handy-computer/gigaam-v4-e2e-rnnt-gguf/resolve/442d9ac7b0e71f6db48ad8021600a51bf48509c8/gigaam-v4-e2e-rnnt-Q8_0.gguf \
    debd6179b9948beba5c60c0944285e577f732610dd50dee1233884e4b46e3e29 gigaam-v4-e2e-rnnt-Q8_0.gguf
if [ "$size" = small ]; then
    get $hub/tencent/Hy-MT3-1.8B-GGUF/resolve/02969629feae5b30a9c084179517a5de188f8862/Hy-MT3-1.8B-Q4_K_M.gguf \
        bae6e591103654ff43ef0de7d1492f6e6df1f955505f6bb2cc52e86fc399a942 Hy-MT3-7B-Q4_K_M.gguf
else
    get $hub/tencent/Hy-MT3-7B-GGUF/resolve/4447cb3fa166b0a9b7219fe942a7fa979ac46423/Hy-MT3-7B-Q4_K_M.gguf \
        e08a5098918c6615e1a84fbe714637237bfdc832e17761bdde4bb65878eb17c9 Hy-MT3-7B-Q4_K_M.gguf
fi
if [ "$(uname -s)" = Darwin ]; then
    if [ ! -f "$folder/phonon-coreml/phonon-31m-en/bundle.json" ]; then
        get https://github.com/gradium-ai/xn-ptts/releases/download/v0.10.2/phonon-31m-en-coreml.zip \
            4019f3cda8e9922872243e5fdbcf33b359ff47f09b66050d7715f993450a4d14 phonon.zip
        unzip -q -o "$folder/phonon.zip" -d "$folder/phonon-coreml"
        rm "$folder/phonon.zip"
    fi
else
    voice=$hub/gradium/phonon-31m-en/resolve/a924866d9e6e2ad91fc3c797d3ef28587f021026
    get $voice/config.json b5d0f88353638370d94035b7d73d7d6577c0554d78f8d7ecfd40490aae39ae85 phonon-31m-en/config.json
    get $voice/tokenizer.json 691a00068fa7b989f2f3e5ae5daa2d1a5bb319f2d5360deafcfb19a8bb6e7936 phonon-31m-en/tokenizer.json
    get $voice/model.q8.gguf a7d9aad2cd6dc66473f24a08bc6d2939030ef4d751ef82349361fbef3272dbae phonon-31m-en/model.q8.gguf
    get $voice/default-voice.safetensors dc537478eaadc1a5257fcda2e3501ab81e14c111a5d95a5838f350db2afd0f1a phonon-31m-en/default-voice.safetensors
fi
