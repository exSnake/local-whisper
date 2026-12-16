# Model Guide

Sottovoce runs two engines. Whisper models run through [WhisperKit](https://github.com/argmaxinc/argmax-oss-swift), as CoreML builds from [`argmaxinc/whisperkit-coreml`](https://huggingface.co/argmaxinc/whisperkit-coreml) on Hugging Face. Parakeet Ultra runs through [FluidAudio](https://github.com/FluidInference/FluidAudio), as the CoreML build in [`FluidInference/parakeet-ultra-coreml`](https://huggingface.co/FluidInference/parakeet-ultra-coreml).

## Models in Settings

| Name in Settings | Model id | Download | Languages | When to pick it |
|------------------|----------|----------|-----------|-----------------|
| Parakeet Ultra | `fluidaudio_parakeet-tdt-ultra` | about 630 MB | 25 European languages, detected automatically | Default. Fastest: a 3 second sentence takes under a tenth of a second on Apple silicon. |
| Whisper Large v3 Turbo | `openai_whisper-large-v3-v20240930_turbo_632MB` | 632 MB | Multilingual | Languages Parakeet Ultra does not cover, or a fixed language. Short wait after each recording. |
| Whisper Large v3 Turbo Full | `openai_whisper-large-v3-v20240930_turbo` | about 1.6 GB | Multilingual | Uncompressed Turbo, for setups that already downloaded it. |
| Whisper Large v3 | `openai_whisper-large-v3-v20240930_626MB` | 626 MB | Multilingual | Highest accuracy at a compressed size. Slower than Turbo. |
| Whisper Large v3 Full | `openai_whisper-large-v3-v20240930` | about 1.6 GB | Multilingual | Uncompressed Large v3, for Macs with plenty of memory. |
| Whisper Small | `openai_whisper-small_216MB` | 216 MB | Multilingual | Macs with little memory, at lower accuracy. |
| Whisper Medium | `openai_whisper-medium` | about 1.5 GB | Multilingual | Legacy entry for setups that already use it. |

The sizes in the compressed ids are the download sizes published in the repository.

With no saved selection, Sottovoce starts with Parakeet Ultra, or with Whisper Large v3 Turbo when the saved language is one Parakeet Ultra does not transcribe. A saved selection of a model missing from this table, such as Distil Large v3 Turbo or Parakeet v3, is replaced by that default at launch.

If a model fails to load, Sottovoce loads Whisper Large v3 Turbo instead, and Parakeet Ultra when Whisper Large v3 Turbo is the one that failed. It tries one replacement per load.

## Parakeet Ultra

Parakeet Ultra is moondream's post-training of NVIDIA Parakeet TDT 0.6B v3. It writes punctuation and capitals, and covers Bulgarian, Croatian, Czech, Danish, Dutch, English, Estonian, Finnish, French, German, Greek, Hungarian, Italian, Latvian, Lithuanian, Maltese, Polish, Portuguese, Romanian, Russian, Slovak, Slovenian, Spanish, Swedish and Ukrainian.

- **Language**: the model detects the language of each recording. The language picker is disabled while it is selected.
- **Vocabulary**: the terms in Settings > Vocabulary bias decoding towards their spelling. Terms shorter than three letters are skipped.
- **Accuracy**: on the Italian FLEURS set its published word error rate is 2.12 %, against 1.68 % for Whisper Large v3 Turbo.
- **Cache**: FluidAudio stores the model in `~/Library/Application Support/FluidAudio/Models/`.

## Licences

| Model | Licence | Attribution |
|-------|---------|-------------|
| Whisper models | MIT | OpenAI, CoreML builds by Argmax |
| Parakeet Ultra | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) | [NVIDIA Parakeet TDT 0.6B v3](https://huggingface.co/nvidia/parakeet-tdt-0.6b-v3), post-trained by [moondream](https://huggingface.co/moondream/parakeet-ultra), CoreML build by [FluidInference](https://huggingface.co/FluidInference/parakeet-ultra-coreml). The CoreML conversion changes the format of the weights. |

## Changing models

1. Click the Sottovoce icon in the menu bar.
2. Open **Settings** and go to the **Model** tab.
3. Select a model.

The first selection of a model downloads it from Hugging Face. Later launches load it from the local cache.
