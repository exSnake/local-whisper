# Architecture

Sottovoce is one SwiftPM executable target (`Sottovoce/`) with a test target (`Tests/SottovoceTests/`). Each Swift file holds one type and is named after it; nested types live in `Type+Member.swift` files beside their owner.

## Project Structure

```
Sottovoce/
├── App/                 # Launch, composition and app-level controllers
│   ├── SottovoceApp.swift              # SwiftUI entry point, empty MenuBarExtra scene
│   ├── AppDelegate.swift               # Status item, popover, launch sequence, hotkey wiring
│   ├── AppDependencies.swift           # The object graph, built once at launch
│   ├── DictationSession.swift          # Published dictation state, error detail and last result
│   ├── Preferences.swift               # User settings read from and written to UserDefaults
│   ├── ProxyEnvironment.swift          # Proxy settings as environment variables
│   ├── EnvironmentWriting.swift        # Seam for writing environment variables
│   ├── ProcessEnvironment.swift        # setenv and unsetenv
│   ├── LegacySettingsMigration.swift   # One-shot import from the previous app name
│   ├── ModelController.swift           # The only owner of model loading
│   ├── PermissionActions.swift         # Grant and refresh commands for the permission rows
│   ├── PermissionRecovery.swift        # Model load and shortcut start after a late grant
│   ├── PermissionRechecks.swift        # Reads the permissions again on activation and key windows
│   ├── ShortcutController.swift        # Current shortcut, its keycaps and the apply action
│   ├── SettingsWindowController.swift  # Shows and reuses the Settings window
│   └── SettingsWindow.swift            # Seam over NSWindow for the controller
├── Coordinators/        # Workflow orchestration
│   ├── HotkeyGesture.swift             # Pure hold, tap and latch state machine
│   ├── DictationCommands.swift         # Start, toggle, stop and cancel, as the gesture and the pill see them
│   ├── DictationSettings.swift         # Live readers of the settings dictation uses
│   ├── HotkeyGestureController.swift   # Feeds hotkey events and deadlines to the gesture
│   └── TranscriptionCoordinator.swift  # Record, mute, transcribe, deliver, cancel
├── Models/              # Values
│   ├── AudioData.swift                 # 16 kHz mono samples
│   ├── LevelMeter.swift                # Smoothed, throttled microphone level
│   ├── TranscriptionRequest.swift      # Audio, language and vocabulary for one transcription
│   ├── TranscriptionState.swift        # Idle, recording, transcribing, error
│   ├── Vocabulary.swift                # Custom terms, duplicate rule and prompt
│   ├── ProxySettings.swift             # Proxy as the user set it
│   ├── ProxyType.swift                 # Proxy scheme saved by raw value
│   ├── Shortcut.swift                  # Dictation shortcut, its rules and default
│   ├── HotkeyEvent.swift               # Tap event reduced to kind, key, repeat and modifiers
│   ├── HotkeyMatcher.swift             # Hotkey state: consume decisions and callbacks per input
│   ├── ShortcutCapture.swift           # Recorder decisions for each key event
│   ├── USKeyMap.swift                  # US key code and Shift for each typeable character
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
│   ├── AudioCaptureService.swift       # One recording at a time and the level stream
│   ├── AudioInput.swift                # Seam for the source of captured chunks
│   ├── MicrophoneInput.swift           # AVAudioEngine input tap
│   ├── AudioConverter.swift            # Tap buffers as 16 kHz mono samples
│   ├── AudioMuteService.swift          # Default output mute and restore
│   ├── TextInjectionService.swift      # Clipboard paste or simulated keypresses
│   ├── ClipboardWriter.swift           # Clears a pasteboard and writes a string to it
│   ├── WritablePasteboard.swift        # The pasteboard calls the writer makes
│   ├── KeyEventPoster.swift            # Tagged key-down and key-up pair with blocking pauses
│   ├── HotkeyManager.swift             # Feeds tap events and Fn flags to the matcher, dispatches callbacks
│   ├── EventTap.swift                  # HID or session keyboard tap with synchronous consume decisions
│   ├── FnMonitor.swift                 # Global and local flagsChanged monitors for the Globe key
│   ├── ShortcutCaptureControl.swift    # Begin and end of a shortcut capture, as the recorder sees the manager
│   ├── ShortcutStore.swift             # Saved shortcut and its fallback rules
│   ├── KeyboardLayout.swift            # Character a key types on the current layout
│   ├── PermissionsService.swift        # Microphone and Accessibility state
│   └── DiagnosticLog.swift             # ~/Library/Logs/Sottovoce.log
├── UI/                  # SwiftUI and AppKit views
│   ├── MenuBar/                        # Popover, its status value and the menu bar glyph
│   ├── Theme/                          # Colour tokens shared by the popover, Settings, the glyph and the pill
│   ├── Components/                     # Keycaps, icon squares, logo, accent styles and progress bar
│   ├── ShortcutFormatter.swift         # Shortcut as keycaps
│   ├── Settings/                       # Settings window: one folder per pane
│   │   ├── Window/                     # Window layout, sidebar and pane list
│   │   └── Dictation/, Model/, Vocabulary/, Permissions/, About/
│   └── Overlay/                        # Floating dictation pill
└── Resources/           # App icon, copied into the .app by scripts/release.sh
```

## Composition

`AppDelegate` runs `LegacySettingsMigration` in `applicationWillFinishLaunching`, before anything reads a setting, and creates the one `AppDependencies` at the start of `applicationDidFinishLaunching`. `AppDependencies` builds the object graph and holds:

- `preferences` (`Preferences`): every user setting as a published property. Creating it writes nothing; each change is stored at once. `selectedModel` falls back to the default when the saved id is no longer offered, and the saved id is left as it was.
- `modelController` (`ModelController`), described below.
- `hotkeyManager` (`HotkeyManager`), the one owner of the shortcut and the keyboard tap, reading and saving the shortcut in the defaults the graph was built with.
- `clipboard` (`ClipboardWriter`) on the general pasteboard, shared by the text injection service and the menu's copy command.
- `permissionsService`, `audioService` and the `coordinator`. The engine is an `EngineSwitch` over a `WhisperEngine` and a `ParakeetEngine`, built here and nowhere else. It goes to `ModelController` and the coordinator; the text injection and mute services go to the coordinator only.
- `session` (`DictationSession`): the dictation state the views and controllers follow, `state`, `errorMessage` and `lastTranscription`.
- `permissionRecovery` (`PermissionRecovery`), described under Permissions.
- `log` (`DiagnosticLog`), passed to `WhisperEngine`, `ParakeetEngine`, `ModelController` and `AppDelegate`.

It applies the proxy through `ProxyEnvironment` once at creation and again after every stored proxy edit (`Preferences.proxyEdits`).

Views receive their dependencies explicitly. `AppDelegate` injects `DictationSession`, `Preferences` and `ModelController` as environment objects, and passes `PermissionActions`, `PermissionsService`, `PermissionRecovery`, `ShortcutController` and the copy, Settings and Quit commands to the views that use them. `MenuBarView` reads the shortcut's keycaps through `ShortcutFormatter.keycaps(of:)`, and `OverlayController` the shortcut label through `HotkeyManager.shortcutString`. The popover's dictation strip shows the `OverlayModel` of `OverlayController`, so it follows the same levels, timer and cancel command as the pill.

## Interface

Each surface splits into a value that decides what is shown, a layout view that draws that value and holds no app state, and a thin view that builds the value from the live objects. Snapshot tests and previews render the layout views from plain values.

**Popover.** `MenuBarStatus` derives what the popover and the status item show from the session, the model controller, the language, the permissions and `PermissionRecovery.needsRelaunch`: the status line and its tone, the block under the header (hint, dictation strip, error or nothing), the model row, whether the permissions block shows, and two short messages (`sessionNotice` under the block, `ModelRow.notice` in the model row). The block follows `DictationSession.state` alone, so an idle session shows no error even while `errorMessage` keeps the last detail. `PopoverContent` lays out a `MenuBarStatus` from `PopoverHeader`, `StateBlock`, `ModelStatusRow`, `PermissionsBlock`, `LastTranscriptionCard` and `PopoverMenuRow`. `MenuBarView` observes the session, preferences, model controller, `PermissionsService` and `PermissionRecovery` and builds the status on each change. `AppDelegate` recomputes the status when any of them changes and applies `GlyphAppearance` to the status item button: tint, dimming and the accessibility label. `MenuBarGlyph` draws the glyph in code.

**Settings.** `SettingsView` hosts `SettingsLayout`: a `SettingsSidebar` over `SettingsPane` and the selected pane. Each pane folder holds a layout view, a wired view and, where the pane decides anything, a state value:

| Pane | Layout | Wired by | State |
|---|---|---|---|
| Dictation | `DictationPane` | `DictationSettingsView` (`ShortcutController`, `Preferences`) | `DictationPaneState` |
| Model | `ModelPane` | `ModelSettingsView` (`ModelController`, `Preferences`) | `ModelListState`, `ModelRowStatus` |
| Vocabulary | `VocabularyPane` | `VocabularySettingsView` (`Preferences`) | |
| Permissions | `PermissionsPane` | `PermissionsSettingsView` (`PermissionsService`, `PermissionRecovery`) | |
| About | `AboutPane` | `AboutView` (bundle icon, `AppVersion`) | `AppVersion` |

`AppVersion` reads `CFBundleShortVersionString` and `CFBundleVersion`, and says `Development build` outside a bundle. `AboutView` loads the logo with `Bundle.main.image(forResource: "AppIcon")`.

**Shared parts.** `UI/Components/` holds what the popover and Settings both draw: `AppLogo`, `IconSquare`, the keycaps (`Keycap`, `KeycapLabel`, `KeycapText`, `ShortcutKeys`, `KeycapMetrics`), `AccentButtonStyle`, `AccentIconLabelStyle` and `ModelProgressBar`. Colours come from `SottovoceColor` (`UI/Theme/`) and its `Color` counterparts prefixed `sv`; sizes from `PopoverMetrics`, `SettingsMetrics`, `KeycapMetrics` and `OverlayMetrics`.

## Transcription engine

`TranscriptionEngine` is the contract between the app and a speech recognizer:

- `isModelLoaded` and `loadedModelID` describe what is in memory. After a fallback the loaded id differs from the selected one.
- `loadProgress` is one stream of progress values from 0 to 1 for every load, ending at 0 on failure. `ModelController` is its only consumer.
- `loadModel(id:)` returns when the load ends and is ignored while a model is loaded or another load runs. `unloadModel()` releases the model.
- `transcribe(_:)` takes a `TranscriptionRequest` (16 kHz `AudioData`, a language code where the empty string asks for detection, and the `Vocabulary` in the user's order) and returns trimmed text.

`WhisperEngine` implements it on WhisperKit. Download options, prompt token encoding, decoding flags, segment joining and the single fallback to `ModelOption.defaultID` are private to it. It reaches WhisperKit through an injected loader returning a `LoadedWhisperModel`, so tests run it on a fake model.

`ParakeetEngine` implements it on FluidAudio for Parakeet Ultra. It reaches FluidAudio through an injected loader returning a `LoadedParakeetModel`; the real one is `FluidAudioParakeetModel`. FluidAudio reports progress once per component of a load, and `RisingProgress` turns it into one series that rises in whole percents and reaches 1 only when the load succeeds. The engine ignores the language of the request because the model detects it, and passes the vocabulary to FluidAudio's decode-time biasing. A failed load leaves it empty.

`EngineSwitch` implements the contract over both engines. It loads each id on the engine its catalog entry names, sends unloads and transcriptions to the engine of the last load, and loads `ModelOption.defaultID` when a model of another engine fails to load. `ModelController` and `TranscriptionCoordinator` hold the switch as their only engine.

The model catalog and its default live in `ModelOption`. Each option names its engine and whether it accepts a language choice. `ModelController` and `Preferences` receive or read it.

## Model loading

`ModelController` is the only caller that loads or unloads the engine's model. It publishes `isModelLoaded`, `loadedModelID` and `loadProgress`.

- `loadAtLaunch(microphoneGranted:)` is called by `AppDelegate` after the permission check, and loads nothing without the microphone. `loadSelected()` loads the saved selection; `PermissionRecovery` calls it after a late Microphone grant.
- `isIdleWithoutModel` is true while no model is in memory and no load or reload runs. A reload counts from the moment `select(_:)` returns.
- `select(_:)` is called by the Model pane. When the model is already selected and loaded it does nothing; otherwise it saves the choice, unloads, publishes the model as unloaded and loads the new one. A model of the other engine goes through the same steps.
- `loadedModelID` is the id of the model in memory, published with `isModelLoaded` after every load. It differs from the saved selection after a fallback or when a selection arrives during another load; the selection stays saved.
- `currentOption` is the catalog entry of the model in memory when one is ready, and of the selected model otherwise. The Model pane reads it to enable the language picker, and marks the card of the model in memory with the checkmark.

## Dictation

`EventTap` creates the keyboard tap at the HID level, which sees events before system shortcuts, or at the session level when that fails, and needs the Accessibility permission. Inside the tap callback it lets events tagged by `KeyEventPoster` through, asks its handler whether to consume each other event, and enables itself again after the system disables it. `FnMonitor` holds a global and a local flagsChanged monitor and removes both together. The three are main actor types: the tap is installed on the main run loop, and its C callback is the one place that assumes main isolation. `HotkeyManager` owns one of each: `start()` installs the tap and, only with a HID tap and a Globe shortcut, the Fn monitors; switching to or from a Globe shortcut restarts them; `stop()` removes both and forgets a held hotkey. It turns each tap event into a `HotkeyEvent`, and the monitors' modifier flags into whether Fn and other modifiers are held, and passes them to `HotkeyMatcher`, together with capture start and end, tap resets and new shortcuts. The matcher answers synchronously whether a tap event is consumed and which transition it caused; the manager logs the transition and runs `onKeyDown`, `onKeyUp` or `onCancel` later on the main queue, unless it has been released by then. `AppDelegate` sets the callbacks with weak references to the manager and the gesture controller, loads the saved shortcut and stops the manager when the app terminates; `PermissionRecovery` starts it after the launch permission check. `start()` returns whether the tap is installed, and `isMonitoring` tells the same at any time. A key shortcut consumes its claimed press, repeats and release, and a release only when its press was. A modifier-only shortcut never consumes; a key or an extra modifier pressed while it is held cancels it and blocks it until every modifier is released. During a capture nothing is consumed or reported, and modifiers still held when it ends block a modifier-only shortcut. A new shortcut leaves a hold in progress as it was.

`HotkeyGesture` maps presses, releases and timeouts to start, stop and cancel actions. `HotkeyGestureController` schedules the double-tap deadline, carries out the actions through `DictationCommands` and follows `DictationSession.state` to keep the gesture in step with recordings started elsewhere.

`TranscriptionCoordinator` implements `DictationCommands`. It is created with the session, `DictationSettings` (readers for language, vocabulary, mute and delivery mode), a permission query, the engine, capture, mute and delivery services, and the sleep that times the error reset. It checks that a model is loaded and both permissions are granted, mutes the output when the preference asks for it, records, transcribes with the language and vocabulary read at that moment, and delivers the text with the delivery mode read after decoding. It is the only writer of `DictationSession`: it publishes `state` before clearing `errorMessage`, sets `errorMessage` before an error `state`, and returns an error state to idle after 3 seconds while the detail stays. The session counter, the request made while a start is running, the transcription task and the error reset stay inside the coordinator. `OverlayController` receives the session, the same commands for pill clicks, the microphone levels from `AudioCaptureService.levelStream` and the preferences.

`AudioCaptureService` records one dictation at a time from an injected `AudioInput` and timestamps chunks with an injected clock reading. `MicrophoneInput`, the app's input, installs a 4096-frame tap on the `AVAudioEngine` input node and converts each buffer synchronously on the audio thread with `AudioConverter`, which copies 16 kHz mono input as it is and converts anything else; only `[Float]` leaves the tap. Each chunk reaches the actor in its own task and is dropped unless a recording is in progress. `LevelMeter` turns the chunks into a level between -55 dB and -15 dB that rises at once, decays by 0.7 and is emitted at most every 40 ms. `levelStream` keeps only the newest unread level; stopping resets the meter and publishes 0.

`TextInjectionService` delivers the text. In paste mode it writes it through `ClipboardWriter`, waits 100 ms on its injected sleep and has `KeyEventPoster` press Command-V for 5 ms. In keypress mode it looks up each character in `USKeyMap`, skips those the US layout cannot type, and presses each key for 2 ms with a 2 ms pause after it. `KeyEventPoster` builds both events before posting either, tags them with `syntheticEventTag`, posts them to the HID tap and pauses with a blocking sleeper; when an event cannot be built it posts nothing for that key. Cancellation is checked before the copy, after the wait and before each character, never between a key-down and its key-up. Delivery goes to whatever has focus, and nothing checks the write or the board before Command-V.

## Settings and logs

- `SettingsWindowController` shows the Settings window and reuses it while it is visible.
- `ShortcutController` gives the Dictation pane the shortcut in use from `HotkeyManager`, its keycaps from `ShortcutFormatter`, `apply(_:)`, which the presets and the recorder both call, and the manager as the recorder's `ShortcutCaptureControl`. `HotkeyManager` rejects a modifier-only shortcut with fewer than two modifiers and keeps the current one.
- `ShortcutRecordingSession` holds one recording: `start` puts the manager in capture mode and installs the local key monitor, `stop` removes the monitor and ends the capture, each once per recording, and no decision is reported after `stop`. It turns each event into a `ShortcutCapture.Input` and reports the `ShortcutCapture.Decision`: pass, beep, cancel or accept a shortcut. Modifier events always reach the rest of the app; key events are consumed.
- `ShortcutRecorderNSView` draws the recorder and acts on the decisions. Leaving its window stops the recording, closing the window also cancels it, and `ShortcutRecorderField` tears it down when SwiftUI dismantles it, after which it starts no recording.
- `DiagnosticLog` appends timestamped lines to `~/Library/Logs/Sottovoce.log`; `report` also prints them to standard output.

## Permissions

`PermissionsService` checks the microphone and Accessibility permissions through injected system calls and publishes them. `checkAllPermissions()` runs at launch and from Check Again, and asks for the microphone while its status is undecided. `recheck()` reads both without asking and publishes only a change. `PermissionActions` offers the grant commands (System Settings link, Accessibility prompt) and the refresh.

`recheck()` runs when the popover opens (`AppDelegate.togglePopover`) and, through `PermissionRechecks`, whenever the app becomes active or any of its windows becomes key, which covers the return from System Settings and the Settings window. Nothing polls. The popover and the Permissions pane observe `PermissionsService`, so a grant shows as soon as it is read.

`PermissionRecovery` starts what launch skipped. `AppDelegate` calls `begin()` after the launch check: it starts the shortcut when Accessibility is granted, then follows both permissions. When Microphone goes from missing to granted and `ModelController.isIdleWithoutModel`, it calls `loadSelected()`. When Accessibility goes from missing to granted and the tap is not installed, it calls `HotkeyManager.start()` once. `needsRelaunch` is true while Accessibility is granted and the last start failed; the popover then says `Needs a restart` and both surfaces show the note to quit and reopen Sottovoce. Revoking Accessibility clears it. `EventTap` checks `AXIsProcessTrusted()` before each creation, and that call reads the current trust, so a start after the grant reaches `CGEvent.tapCreate`. Whether the system accepts that tap in the same process has not been observed on a real grant; when it refuses, `needsRelaunch` turns on.
## Tests

`swift test` runs the suite in `Tests/SottovoceTests/`. Tests use the fakes in `Support/` and never touch the real defaults domain, the process environment, the pasteboard, event taps, output mute, on-screen windows, WhisperKit or FluidAudio model loading. `SOTTOVOCE_E2E=1 swift test --filter ParakeetEndToEndTests` downloads Parakeet Ultra into a temporary directory and transcribes an Italian and an English sentence spoken by the system voices. `IsolatedDefaults` gives each test a defaults suite in a temporary directory, and `DictationHarness` runs the coordinator on fakes, with `ManualSleeper` in place of the error reset delay. `HotkeyScenarios` scripts tap events, Fn monitor flags, captures, tap resets and rebinding through `HotkeyManager`, and `HeldModifiers` stands in for the keyboard state read when a capture ends. Delivery tests write a private named pasteboard or a `FakePasteboard`, and record key events, blocking pauses and the paste wait in `PostedKeyEvents` instead of posting or sleeping. `FakeInputSystem` gives `EventTap` and `FnMonitor` a fake trust check, Mach ports in place of taps and numbered monitor tokens, and runs the tap callback as the system would. `FakeAudioInput` hands chunks to `AudioCaptureService` in place of the microphone, and `SteppingClock` gives it clock readings that move only when a test advances them and announces each one, so a test waits for a chunk to be handled without sleeping. `AudioConverter` tests convert synthetic PCM buffers and never open an audio device. `FakeLocalMonitor` and `CaptureControlSpy` stand in for the recorder's key monitor and the manager's capture mode.

Snapshot tests render views offscreen and write PNG files for review; they are skipped unless `SOTTOVOCE_SNAPSHOTS` names an output directory: `SOTTOVOCE_SNAPSHOTS=/tmp/snapshots swift test --filter Snapshot`. `SnapshotRenderer.write(_:name:)` hosts any view in a borderless offscreen window and writes `<name>-light.png` and `<name>-dark.png` at the size the view fits. `PopoverSnapshotTests.cases` lists one popover state per line as a file name and a `MenuBarStatus.fixture(...)`, whose arguments default to a ready app with the default model, so a new state is one more line. `SettingsSnapshotTests.cases` does the same for the panes at the default window size, each line naming the pane and building its layout view from plain values. The pulsing recording dot does not appear in the offscreen render.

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
3. Read it where it is used through `AppDependencies.preferences`; for dictation, add a reader to `DictationSettings`.

### Changing the Default Shortcut

Edit `Shortcut.default` in `Models/Shortcut.swift`. The default is `Control+Shift+Space`.

### Debugging Transcription

`WhisperEngine` creates WhisperKit with `verbose: true` and `logLevel: .debug`. Load outcomes are also appended to `~/Library/Logs/Sottovoce.log`.

## Troubleshooting

| Issue | Solution |
|-------|----------|
| Hotkey not working | Check Accessibility permission in System Settings; if the popover says Needs a restart, quit and reopen |
| No audio captured | Check Microphone permission |
| Text not injected | Check Accessibility access and try Simulate keypresses |
| Model load fails | Check network for first download, then cached locally |

### Text Injection Notes

- The default mode writes to the general pasteboard and sends Command + V.
- Simulated keypresses use a US keyboard layout mapping.
- Test in various apps: TextEdit, Safari, VS Code, Terminal
