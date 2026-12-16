# Architecture

Sottovoce is one SwiftPM executable target (`Sottovoce/`) with a test target (`Tests/SottovoceTests/`). Each Swift file holds one type and is named after it; nested types live in `Type+Member.swift` files beside their owner.

## Project Structure

```
Sottovoce/
├── App/                 # Launch, composition and app-level controllers
│   ├── SottovoceApp.swift              # SwiftUI entry point, empty MenuBarExtra scene
│   ├── AppDelegate.swift               # Status item, popover, launch sequence, hotkey wiring
│   ├── AppState.swift                  # Dictation state and the services, created once
│   ├── Preferences.swift               # User settings read from and written to UserDefaults
│   ├── ProxyEnvironment.swift          # Proxy settings as environment variables
│   ├── EnvironmentWriting.swift        # Seam for writing environment variables
│   ├── ProcessEnvironment.swift        # setenv and unsetenv
│   ├── LegacySettingsMigration.swift   # One-shot import from the previous app name
│   ├── ModelController.swift           # The only owner of model loading
│   ├── PermissionActions.swift         # Grant and refresh commands for the permission rows
│   ├── SettingsWindowController.swift  # Shows and reuses the Settings window
│   └── SettingsWindow.swift            # Seam over NSWindow for the controller
├── Coordinators/        # Workflow orchestration
│   ├── HotkeyGesture.swift             # Pure hold, tap and latch state machine
│   ├── HotkeyGestureController.swift   # Feeds hotkey events and deadlines to the gesture
│   └── TranscriptionCoordinator.swift  # Record, mute, transcribe, deliver, cancel
├── Models/              # Values
│   ├── AudioData.swift                 # 16 kHz mono samples
│   ├── TranscriptionRequest.swift      # Audio, language and vocabulary for one transcription
│   ├── TranscriptionState.swift        # Idle, recording, transcribing, error
│   ├── Vocabulary.swift                # Custom terms, duplicate rule and prompt
│   ├── ProxySettings.swift             # Proxy as the user set it
│   ├── ModelOption.swift               # Model catalog, its engines and the default model id
│   └── ModelEngine.swift               # Whisper or Parakeet
├── Services/            # System and engine adapters
│   ├── TranscriptionEngine.swift       # Contract every speech engine implements
│   ├── WhisperEngine.swift             # WhisperKit implementation of the contract
│   ├── LoadedWhisperModel.swift        # Seam over a loaded WhisperKit instance
│   ├── ParakeetEngine.swift            # FluidAudio implementation of the contract
│   ├── LoadedParakeetModel.swift       # Seam over a loaded FluidAudio model
│   ├── FluidAudioParakeetModel.swift   # Parakeet Ultra download, load and decoding
│   ├── EngineSwitch.swift              # Routes each catalog model to its engine
│   ├── RisingProgress.swift            # One rising progress series from restarting reports
│   ├── AudioCaptureService.swift       # AVAudioEngine capture and level stream
│   ├── AudioMuteService.swift          # Default output mute and restore
│   ├── TextInjectionService.swift      # Clipboard paste or simulated keypresses
│   ├── HotkeyManager.swift             # Global event tap and shortcut storage
│   ├── PermissionsService.swift        # Microphone and Accessibility state
│   └── DiagnosticLog.swift             # ~/Library/Logs/Sottovoce.log
├── UI/                  # SwiftUI and AppKit views
│   ├── MenuBarView.swift               # Popover
│   ├── SettingsView.swift              # Settings sidebar
│   ├── Settings/                       # Model, Vocabulary, Permissions and About tabs
│   │   └── Shortcuts/                  # Shortcut tab and recorder
│   └── Overlay/                        # Floating dictation pill
└── Resources/           # App icon
```

## Composition

`AppState.shared` builds the object graph once, on first access. `AppDelegate` runs `LegacySettingsMigration` in `applicationWillFinishLaunching`, before anything reads a setting, and touches `AppState` from `applicationDidFinishLaunching` on.

`AppState` owns:

- `preferences` (`Preferences`): every user setting as a published property. Creating it writes nothing; each change is stored at once. `selectedModel` falls back to the default when the saved id is no longer offered, and the saved id is left as it was.
- `modelController` (`ModelController`), described below.
- `permissionsService`, `audioService`, `transcriptionEngine` (an `EngineSwitch` over a `WhisperEngine` and a `ParakeetEngine`), `textInjectionService`, `audioMuteService` and the `coordinator`.
- The dictation state the views and controllers follow: `transcriptionState`, `errorMessage`, `lastTranscription`.

It applies the proxy through `ProxyEnvironment` once at creation and again after every stored proxy edit (`Preferences.proxyEdits`).

Views receive their dependencies explicitly. `AppDelegate` injects `AppState`, `Preferences` and `ModelController` as environment objects, and passes `PermissionActions` and the Settings and Quit commands to the views that use them.

## Transcription engine

`TranscriptionEngine` is the contract between the app and a speech recognizer:

- `isModelLoaded` and `loadedModelID` describe what is in memory. After a fallback the loaded id differs from the selected one.
- `loadProgress` is one stream of progress values from 0 to 1 for every load, ending at 0 on failure. `ModelController` is its only consumer.
- `loadModel(id:)` returns when the load ends and is ignored while a model is loaded or another load runs. `unloadModel()` releases the model.
- `transcribe(_:)` takes a `TranscriptionRequest` (16 kHz `AudioData`, a language code where the empty string asks for detection, and the `Vocabulary` in the user's order) and returns trimmed text.

`WhisperEngine` implements it on WhisperKit. Download options, prompt token encoding, decoding flags, segment joining and the single fallback to `ModelOption.defaultID` are private to it. It reaches WhisperKit through an injected loader returning a `LoadedWhisperModel`, so tests run it on a fake model.

`ParakeetEngine` implements it on FluidAudio for Parakeet Ultra. It reaches FluidAudio through an injected loader returning a `LoadedParakeetModel`; the real one is `FluidAudioParakeetModel`. It forwards FluidAudio's download and load progress as one series that rises in whole percents and reaches 1 only when the load succeeds, ignores the language of the request because the model detects it, and passes the vocabulary to FluidAudio's decode-time biasing. A failed load leaves it empty.

`EngineSwitch` implements the contract over both engines. It loads each id on the engine its catalog entry names, sends unloads and transcriptions to the engine of the last load, and loads `ModelOption.defaultID` when a model of another engine fails to load. `ModelController` and `TranscriptionCoordinator` hold the switch as their only engine.

The model catalog and its default live in `ModelOption`. Each option names its engine and whether it accepts a language choice. `ModelController` and `Preferences` receive or read it.

## Model loading

`ModelController` is the only caller that loads or unloads the engine's model. It publishes `isModelLoaded`, `loadedModelID` and `loadProgress`.

- `loadAtLaunch(microphoneGranted:)` is called by `AppDelegate` after the permission check, and loads nothing without the microphone.
- `select(_:)` is called by the Model tab. When the model is already selected and loaded it does nothing; otherwise it saves the choice, unloads, publishes the model as unloaded and loads the new one. A model of the other engine goes through the same steps.
- `loadedModelID` is the id of the model in memory, published with `isModelLoaded` after every load. It differs from the saved selection after a fallback or when a selection arrives during another load; the selection stays saved.
- `currentOption` is the catalog entry of the model in memory when one is ready, and of the selected model otherwise. The Model tab reads it to enable the language picker, and marks the card of the model in memory with the checkmark.

## Dictation

`HotkeyGesture` maps presses, releases and timeouts to start, stop and cancel actions. `HotkeyGestureController` schedules the double-tap deadline and keeps the gesture in step with recordings started elsewhere.

`TranscriptionCoordinator` checks that a model is loaded and both permissions are granted, mutes the output when the preference asks for it, records, transcribes with the language and vocabulary read at that moment, and delivers the text with the delivery mode read after decoding. `OverlayController` routes pill clicks to the same coordinator and reads microphone levels from `AudioCaptureService.levelStream`.

## Settings, permissions and logs

- `SettingsWindowController` shows the Settings window and reuses it while it is visible.
- `PermissionsService` checks the microphone and Accessibility permissions through injected system calls and publishes the result. `PermissionActions` offers the grant commands (System Settings link, Accessibility prompt) and the refresh.
- `DiagnosticLog` appends timestamped lines to `~/Library/Logs/Sottovoce.log`; `report` also prints them to standard output.

## Tests

`swift test` runs the suite in `Tests/SottovoceTests/`. Tests use the fakes in `Support/` and never touch the real defaults domain, the process environment, the pasteboard, event taps, output mute, on-screen windows, WhisperKit or FluidAudio model loading. `SOTTOVOCE_E2E=1 swift test --filter ParakeetEndToEndTests` downloads Parakeet Ultra into a temporary directory and transcribes an Italian and an English sentence spoken by the system voices. `IsolatedDefaults` gives each test a defaults suite in a temporary directory, and `DictationHarness` runs the coordinator on fakes.

## Dependencies

- [WhisperKit](https://github.com/argmaxinc/argmax-oss-swift) (Argmax SDK 1.1.1+): on-device Whisper transcription with CoreML
- [FluidAudio](https://github.com/FluidInference/FluidAudio) (0.18.7+): on-device Parakeet transcription with CoreML

## Development

### Build Commands

```bash
# Debug build
swift build

# Tests
swift test

# Release build
swift build -c release

# Run
swift run

# Open in Xcode
open Package.swift
```

### Adding a New Setting

1. Add a published property to `Preferences`, read it in `init(defaults:)` and store it in `didSet`.
2. Bind it in the Settings view through `@EnvironmentObject var preferences: Preferences`.
3. Read it where it is used through `AppState.preferences`.

### Changing the Default Shortcut

Edit the default key code and modifiers in `Services/HotkeyManager.swift`. The default is `Control+Shift+Space`.

### Debugging Transcription

`WhisperEngine` creates WhisperKit with `verbose: true` and `logLevel: .debug`. Load outcomes are also appended to `~/Library/Logs/Sottovoce.log`.

## Troubleshooting

| Issue | Solution |
|-------|----------|
| Hotkey not working | Check Accessibility permission in System Settings |
| No audio captured | Check Microphone permission |
| Text not injected | Check Accessibility access and try Simulate keypresses |
| Model load fails | Check network for first download, then cached locally |

### Text Injection Notes

- The default mode writes to the general pasteboard and sends Command + V.
- Simulated keypresses use a US keyboard layout mapping.
- Test in various apps: TextEdit, Safari, VS Code, Terminal
