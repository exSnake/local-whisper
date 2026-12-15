# Model Guide

LocalWhisper runs Whisper through [WhisperKit](https://github.com/argmaxinc/argmax-oss-swift). Models are CoreML builds from [`argmaxinc/whisperkit-coreml`](https://huggingface.co/argmaxinc/whisperkit-coreml) on Hugging Face.

## Models in Settings

| Name in Settings | Model id | Download | Languages | When to pick it |
|------------------|----------|----------|-----------|-----------------|
| Whisper Large v3 Turbo | `openai_whisper-large-v3-v20240930_turbo_632MB` | 632 MB | Multilingual | Default. Short wait after each recording. |
| Whisper Large v3 Turbo Full | `openai_whisper-large-v3-v20240930_turbo` | about 1.6 GB | Multilingual | Uncompressed Turbo, for setups that already downloaded it. |
| Whisper Large v3 | `openai_whisper-large-v3-v20240930_626MB` | 626 MB | Multilingual | Highest accuracy at a compressed size. Slower than Turbo. |
| Whisper Large v3 Full | `openai_whisper-large-v3-v20240930` | about 3 GB | Multilingual | Uncompressed Large v3, for Macs with plenty of memory. |
| Whisper Small | `openai_whisper-small_216MB` | 216 MB | Multilingual | Macs with little memory, at lower accuracy. |
| Whisper Medium | `openai_whisper-medium` | about 1.5 GB | Multilingual | Legacy entry for setups that already use it. |

The sizes in the compressed ids are the download sizes published in the repository.

If a model fails to load, LocalWhisper loads Whisper Large v3 Turbo instead. A saved selection of a model missing from this table, such as Distil Large v3 Turbo or Parakeet v3, is replaced by the default at launch.

## Changing models

1. Click the LocalWhisper icon in the menu bar.
2. Open **Settings** and go to the **Model** tab.
3. Select a model.

The first selection of a model downloads it from Hugging Face. Later launches load it from the local cache.
