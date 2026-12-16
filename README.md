<p align="center">
  <img src="docs/brand/logo-a.svg" width="112" height="112" alt="">
</p>
<h1 align="center">Sottovoce</h1>
<p align="center">A macOS menu bar app that uses WhisperKit or FluidAudio to transcribe speech on your Mac and insert text at the cursor.</p>
<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-126963" alt="MIT license"></a>
  <img src="https://img.shields.io/badge/macOS-15%2B-263D51" alt="macOS 15 or later">
  <img src="https://img.shields.io/badge/Swift_tools-6.0-B34422" alt="Swift tools 6.0">
</p>

## Dictate

Click in a text field and wait for the model to load. The default shortcut is **Command + Option** held together. Recording starts after 0.2 seconds of holding, so shortcuts such as Command + Option + Esc still reach their app.

| Gesture | Action |
| --- | --- |
| Hold to talk | Hold the shortcut while speaking. Release it to transcribe and insert the text. |
| Double-tap | Tap the shortcut twice to record hands-free. Press it again to finish. |
| Single quick tap | With a key shortcut, recording starts on the first press and cancels if a second press does not follow within 0.4 seconds. With a modifier-only shortcut, a quick tap records nothing. |

To change the shortcut, open **Settings > Dictation** from the menu bar. A function key such as **F5** works alone. For a modifier-only shortcut, press and release two or more modifiers together, such as **Control + Shift**. **Control + Shift + Space**, the default before 1.2, is in **Presets**; a shortcut you chose yourself stays as it is.

The text goes to the app and text field that had focus when the recording stopped. If focus moves, or something else changes the clipboard before the paste, the text is kept back and you can copy it from **Last transcription** in the menu bar.

### On-screen indicator

The pill stays visible while idle. Click it to start recording and click again to finish. Click **X** during recording or transcription to cancel. Drag the pill to the left, bottom or right edge of the screen.

| Idle | Live microphone level | Transcribing | Error |
| :---: | :---: | :---: | :---: |
| <img src="docs/images/pill-idle.png" width="240" alt="Dimmed pill"> | <img src="docs/images/pill-recording.png" width="240" alt="Recording dot, level bars and elapsed time"> | <img src="docs/images/pill-transcribing.png" width="240" alt="Three dots and the word Transcribing"> | <img src="docs/images/pill-error.png" width="240" alt="Microphone unavailable"> |

These illustrations come from the design sketch. To hide the pill, turn off **Show on-screen indicator** in **Settings > Dictation**.

## Install

Sottovoce runs on Apple silicon Macs with macOS 15 or later.

1. Download `Sottovoce-X.Y.Z.dmg` from the latest [release](https://github.com/exSnake/sottovoce/releases/latest).
2. Open the DMG and drag **Sottovoce** onto **Applications**.
3. Open Sottovoce from Applications. Its icon appears in the menu bar.

The app is signed with a Developer ID and notarized by Apple, so it opens with a double click.

### Updates

Sottovoce checks for a new version once a day and asks before installing it. To check now, choose **Check for Updates…** in the menu bar, or in **Settings > About**, where **Check for updates automatically** turns the daily check off. Builds from source have no updater.

### Build from source

Building needs Xcode 26 or later (Swift 6.2 or later). Run these commands from the repository root.

```sh
swift build
.build/debug/Sottovoce
```

`scripts/release.sh` builds `dist/Sottovoce.app` with an ad hoc signature and an unsigned DMG around it. The app opens only on the Mac that built it. A copy sent to another Mac is blocked by Gatekeeper: install the notarized release there.

### Permissions and first launch

On the first launch macOS asks for **Microphone** access, then for **Accessibility** access, which Sottovoce needs to hear the shortcut and insert text. The Accessibility prompt opens **System Settings > Privacy & Security > Accessibility** (on macOS 27: **Device Control and Data Access**), where you turn on Sottovoce. The menu bar popover and **Settings > Permissions** list both, with **Open Settings** next to each one still missing. In **System Settings > Privacy & Security** the app is listed as **Sottovoce**.

Sottovoce reads the permissions again when you come back to it, so a grant shows without restarting. After a Microphone grant the model starts loading. After an Accessibility grant the shortcut starts; if macOS still refuses it, the popover says **Needs a restart**: quit and reopen Sottovoce.

Grants given to builds named LocalWhisper do not apply, because the bundle identifier is now `com.exsnake.sottovoce`. Settings saved by those builds are copied over on the first launch.

## Models and vocabulary

- **Settings > Model** defaults to Parakeet Ultra (about 630 MB, 25 European languages, the fastest). When the saved language is one Parakeet Ultra does not transcribe, such as Japanese, it defaults to Whisper Large v3 Turbo (632 MB, multilingual). The picker also lists Whisper Large v3 Turbo Full (about 1.6 GB), Whisper Large v3 (626 MB), Whisper Large v3 Full (about 1.6 GB), Whisper Small (216 MB) and the legacy Whisper Medium (about 1.5 GB). See the [model guide](docs/models.md) for when to pick each one.
- **Language** defaults to English. The picker includes Chinese, Spanish, French, German, Japanese, Korean and Auto-detect. See [Fork](#fork) for the Italian and language detection changes.
- **Language** applies to Whisper models. Parakeet Ultra detects the language of each recording.
- **Settings > Vocabulary** accepts names and technical terms. WhisperKit receives the list as spelling hints in the transcription prompt, and FluidAudio biases decoding towards them.

## Privacy

Audio capture and transcription run on your Mac. The first download of each model requires an internet connection. By default, the app replaces the clipboard contents with the transcript and sends Command + V. Enable **Simulate keypresses** to type the text directly.

## Fork

Sottovoce is a fork of [t2o2/local-whisper](https://github.com/t2o2/local-whisper), whose last commit is dated 14 May 2026.

- The shortcut handler consumes a key release only when the matching press triggered the shortcut. Ordinary presses of keys such as Space pass through to other apps.
- The fork removes debug logging that wrote every key event to `/tmp`.
- The fork adds the draggable recording indicator, hold-to-talk and hands-free gestures, and modifier-only shortcuts.
- The `add-italian-language` branch adds Italian to the language picker and enables WhisperKit language detection for Auto-detect.

See the [architecture guide](docs/architecture.md) for the recording and transcription workflow.

## Releasing

A release gets its DMG from one of two flows. Pick one per release.

### From a Mac

The Mac needs the Developer ID Application certificate (team `2JLZYP3FKD`) and a notarytool keychain profile. Create the profile once:

```sh
xcrun notarytool store-credentials notary --apple-id <apple-id> --team-id 2JLZYP3FKD
```

Then build and publish:

```sh
SIGN_IDENTITY="Developer ID Application" NOTARY_PROFILE=notary ./scripts/release.sh X.Y.Z
gh release create vX.Y.Z dist/Sottovoce-X.Y.Z.dmg dist/appcast.xml --generate-notes
```

A release uploads the DMG and `appcast.xml` from the same build, since the appcast signs that DMG's bytes. Stable versions are plain numbers such as `1.2.0`: Sparkle treats `1.2.0-beta` as equal to `1.2.0`.

The build needs the EdDSA key pair of the update feed: the public key in `SPARKLE_PUBLIC_KEY` in `scripts/release.sh`, the private key in the login Keychain, where Sparkle's `generate_keys` stores it, or in `SPARKLE_PRIVATE_KEY` or `SPARKLE_PRIVATE_KEY_FILE`. The script writes `dist/appcast.xml`, the feed every installed copy reads from the latest release.

The script signs the app with the hardened runtime and `Sottovoce/Sottovoce.entitlements`, notarizes and staples the app, builds the DMG, notarizes and staples the DMG, runs the Gatekeeper checks and writes the appcast. It stops at the first step that fails and prints the notary log of a rejected submission. Without `SIGN_IDENTITY` it signs ad hoc and skips notarization and the appcast.

### From CI

With the secrets listed at the top of `.github/workflows/release.yml`, pushing a `vX.Y.Z` tag is the whole release: the Release workflow notarizes and publishes the DMG and `appcast.xml`.

The workflow publishes only when every secret is set and the release for the tag holds neither the DMG nor `appcast.xml`. Without a published release it reads the draft with that tag, since publishing would finalize it: a draft holding both files stays a draft to publish by hand, and more than one draft for the tag fails the workflow. The tag that `gh release create` pushes in the Mac flow arrives with both attached, so the workflow builds ad hoc as a check, keeps that DMG as a workflow artifact and leaves the release as it is. When the release holds only one of the two, the workflow fails and names it: delete it, or upload the missing file from the same build by hand. It never replaces or deletes a release asset.

## License

[MIT](LICENSE). Copyright (c) 2024 LocalWhisper, Copyright (c) 2026 exSnake.

Third-party components:

- [FluidAudio](https://github.com/FluidInference/FluidAudio) by FluidInference, Apache License 2.0.
- [WhisperKit](https://github.com/argmaxinc/argmax-oss-swift) by Argmax, MIT.
- [Sparkle](https://github.com/sparkle-project/Sparkle), MIT.
- Parakeet Ultra, downloaded on first use: [NVIDIA Parakeet TDT 0.6B v3](https://huggingface.co/nvidia/parakeet-tdt-0.6b-v3), post-trained by [moondream](https://huggingface.co/moondream/parakeet-ultra) and converted to CoreML by [FluidInference](https://huggingface.co/FluidInference/parakeet-ultra-coreml), licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
