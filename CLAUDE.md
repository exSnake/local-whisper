# CLAUDE.md - Sottovoce Development Guidelines

## Project Overview

Sottovoce is a macOS menu bar application for local voice-to-text transcription using WhisperKit or FluidAudio. It captures audio via global hotkeys and injects transcribed text into any focused application.

## Build Commands

```bash
# Build the project
swift build

# Run the tests
swift test

# Run the app
swift run

# Build for release
swift build -c release

# Open in Xcode
open Package.swift
```

## Architecture

`docs/architecture.md` describes the structure in full. In short:

1. **AppDependencies** (`App/AppDependencies.swift`): builds the services, the one `HotkeyManager` and the `DictationSession` once, after the legacy settings migration; `AppDelegate` owns it
   - `DictationSession` (`App/DictationSession.swift`): the published dictation state (`state`, `isStarting`, `errorMessage`, `deliveryFailure`, `lastTranscription`), written only by the coordinator
2. **Preferences** (`App/Preferences.swift`): user settings, read from and written to UserDefaults
3. **ModelController** (`App/ModelController.swift`): the only owner of model loading and load progress; a model chosen during a load or a dictation waits in `pendingModelID`, and a load that leaves no model publishes `loadFailure`
   - `PermissionRecovery` (`App/PermissionRecovery.swift`): loads the model and starts the shortcut after a late grant; `PermissionRechecks` reads the permissions again when the app becomes active or a window becomes key
   - `UpdateController` (`App/UpdateController.swift`): the update check and its automatic setting over a `SoftwareUpdater`; `SparkleUpdater` exists only in a bundle whose Info.plist has a feed and a public key, so `swift run` and tests have no updater
4. **TranscriptionCoordinator** (`Coordinators/`): hotkey → record → transcribe → deliver; the gesture controller and the overlay reach it through `DictationCommands`
5. **Services** (`Services/`):
   - `TranscriptionEngine`: the contract a speech engine implements; `WhisperEngine` is the WhisperKit implementation, `ParakeetEngine` the FluidAudio one, and `EngineSwitch` routes each model to its engine
   - `AudioCaptureService`: 16 kHz mono recording and the level stream; composes an injected `AudioInput` (`MicrophoneInput` with `AudioConverter` in the app) and `LevelMeter` (`Models/`)
   - `TextInjectionService`: clipboard paste with Command + V, or simulated keypresses that type any Unicode text; composes `ClipboardWriter`, `KeyEventPoster` and `USKeyMap` (`Models/`), and throws `DeliveryFailure` when the clipboard refuses or loses the text, or the destination read at stop changed
   - `AudioMuteService`: mutes the default output while recording and unmutes that same device, also when the app quits
   - `HotkeyManager`: turns tap events and Fn flags into hotkey callbacks through `HotkeyMatcher`; the recorder suspends it through `ShortcutCaptureControl`
   - `EventTap` and `FnMonitor`: the keyboard event tap and the Globe key monitors `HotkeyManager` owns
   - `PermissionsService`: microphone and Accessibility state
   - `SoftwareUpdater` and `SparkleUpdater`: the updater seam and its Sparkle implementation
6. **UI** (`UI/`): `MenuBar/` (popover, `MenuBarStatus`, glyph), `Settings/` (one folder per pane, each with a layout view, a wired view and its state value), `Components/` and `Theme/` (shared parts and colour tokens), `Overlay/` (the on-screen pill)

### Key Patterns

- **Actor isolation**: services and engines are Swift actors
- **@MainActor**: AppDependencies, DictationSession, Preferences, controllers, coordinators, views, and the hotkey input (`HotkeyManager`, `EventTap`, `FnMonitor`)
- **Dependency injection**: views receive commands and environment objects from AppDelegate; system calls are injected where tests need to replace them
- **Views decide nothing**: a value (`MenuBarStatus`, `DictationPaneState`, `ModelListState`) decides what is shown, and the layout view draws it

## Key Files

| File | Purpose |
|------|---------|
| `Package.swift` | SPM manifest (WhisperKit from argmax-oss-swift, FluidAudio, Sparkle), and the rpath to the bundled frameworks |
| `App/AppDelegate.swift` | Menu bar setup, launch sequence, hotkey wiring |
| `App/PermissionRecovery.swift` | Model load and shortcut start after a permission is granted |
| `UI/MenuBar/MenuBarStatus.swift` | What the popover and the status item show |
| `UI/Settings/Window/SettingsView.swift` | Settings window content and pane wiring |
| `scripts/release.sh` | Builds the .app bundle with Sparkle embedded and the DMG; signs with Developer ID and notarizes when `SIGN_IDENTITY` and `NOTARY_PROFILE` are set; then writes `dist/appcast.xml`, which needs `SPARKLE_PUBLIC_KEY` and the EdDSA private key |
| `Services/SparkleUpdater.swift` | Sparkle's standard updater, started only with an `UpdateFeed` |
| `App/Preferences.swift` | Persisted settings |
| `Services/AudioCaptureService.swift` | Microphone recording in Whisper format |
| `Services/MicrophoneInput.swift` | AVAudioEngine tap, converted on the audio thread by `AudioConverter` |
| `Services/WhisperEngine.swift` | WhisperKit model loading and transcription |
| `Services/ParakeetEngine.swift` | Parakeet Ultra loading and transcription through FluidAudio |
| `Services/TextInjectionService.swift` | Paste or type the text into the focused app |
| `Services/ClipboardWriter.swift` | The one pasteboard writer, for the paste and the menu's copy |
| `Services/KeyEventPoster.swift` | Tagged key-down and key-up pairs for paste and typing |

## Common Tasks

### Adding a new setting
1. Add a published property to `Preferences`, read in `init(defaults:)` and stored in `didSet`
2. Bind it in the Settings view through `@EnvironmentObject var preferences: Preferences`
3. Read it where it is used through `AppDependencies.preferences`; for dictation, add a reader to `DictationSettings`

### Changing the default shortcut
Edit `Shortcut.default` in `Models/Shortcut.swift`, and keep it first in `ShortcutPreset.all`. The default is `Command+Option` held together, a modifier-only shortcut. It applies to users with no saved shortcut; a shortcut chosen in Settings is saved and kept.

### Changing the default or fallback model
Edit `defaultID(language:)` and `fallbackID(for:)` in `Models/ModelOption.swift`, and keep the default first in `ModelOption.all`. The default is Parakeet Ultra, or Whisper Large v3 Turbo for a saved language Parakeet does not transcribe. A failed load falls back to Whisper Large v3 Turbo, or to Parakeet Ultra when Turbo failed, once.

### Debugging transcription
`WhisperEngine` creates WhisperKit with `verbose: false` and `logLevel: .none`, since the SDK logs prompts and decoded text publicly. Load outcomes are also written to `~/Library/Logs/Sottovoce.log`. Both engines name a failed load by its error domain and code. Dictated text, vocabulary terms and proxy addresses stay out of every diagnostic.

## Dependencies

- **WhisperKit** (Argmax SDK 1.1.1+): on-device Whisper transcription with CoreML
- **FluidAudio** (0.18.7+): on-device Parakeet transcription with CoreML
- **Sparkle** (2.11.0+): in-place updates; the feed is `appcast.xml` on the latest GitHub release, and `generate_appcast` ships in `.build/artifacts/sparkle/Sparkle/bin`

### Releasing
```bash
SIGN_IDENTITY="Developer ID Application" NOTARY_PROFILE=notary ./scripts/release.sh X.Y.Z
gh release create vX.Y.Z dist/Sottovoce-X.Y.Z.dmg dist/appcast.xml --generate-notes
```
Upload the DMG and `appcast.xml` from the same build, since the appcast signs that DMG's bytes. Stable versions are plain numbers such as `1.2.0`: Sparkle treats `1.2.0-beta` as equal to `1.2.0`.
The appcast is signed with the EdDSA private key from the login Keychain, `SPARKLE_PRIVATE_KEY` or `SPARKLE_PRIVATE_KEY_FILE`. Never commit the private key.

## Testing Notes

- Test text injection in various apps: TextEdit, Safari, VS Code, Terminal
- Paste works where Command + V does; Simulate keypresses covers apps that do not accept it
- Tests run on fakes and never load a model, post events, start Sparkle or touch the real defaults domain
- Model loading takes ~30s for large-v3 on first run
- Snapshots: `SOTTOVOCE_SNAPSHOTS=/tmp/snapshots swift test --filter Snapshot` writes light and dark PNGs of the popover and Settings states

## Troubleshooting

| Issue | Solution |
|-------|----------|
| Hotkey not working | Check Accessibility permission in System Settings (on macOS 27: Device Control and Data Access); if the popover says Needs a restart, quit and reopen |
| No audio captured | Check Microphone permission |
| Text not injected | Check Accessibility access (on macOS 27: Device Control and Data Access) and try Simulate keypresses |
| Text kept back with an error | Focus or the clipboard changed before delivery; copy the text from Last transcription in the menu bar |
| Model load fails | Check network for first download, then cached locally; the fallback model loads in its place |
