# Architecture

Sottovoce is one SwiftPM executable target (`Sottovoce/`) with a test target (`Tests/SottovoceTests/`). Each Swift file holds one type and is named after it; nested types live in `Type+Member.swift` files beside their owner.

## Project Structure

```
Sottovoce/
├── App/                 # Launch, composition and app-level controllers
│   ├── SottovoceApp.swift              # SwiftUI entry point, empty MenuBarExtra scene
│   ├── AppDelegate.swift               # Status item, popover, launch sequence, hotkey wiring
│   ├── QuitGate.swift                  # One answer to a pending quit, at the end of the work or the time limit
│   ├── AppDependencies.swift           # The object graph, built once at launch
│   ├── DictationSession.swift          # Published dictation state, error detail and last result
│   ├── Preferences.swift               # User settings read from and written to UserDefaults
│   ├── ProxyEnvironment.swift          # Proxy settings as environment variables
│   ├── EnvironmentWriting.swift        # Seam for writing environment variables
│   ├── ProcessEnvironment.swift        # setenv and unsetenv
│   ├── LegacySettingsMigration.swift   # One-shot import from the previous app name
│   ├── ModelController.swift           # The only owner of model loading
│   ├── PermissionActions.swift         # Grant and refresh commands for the permission rows
│   ├── LaunchPermissionRequest.swift   # Microphone then Accessibility prompt, once per launch
│   ├── PermissionRecovery.swift        # Model load and shortcut start after a late grant
│   ├── PermissionRechecks.swift        # Reads the permissions again on activation and key windows
│   ├── ShortcutController.swift        # Current shortcut, its keycaps and the apply action
│   ├── UpdateController.swift          # The update check and its setting, for the popover and About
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
│   ├── ModelOption.swift               # Model catalog, its engines, the default and the fallback
│   ├── ModelEngine.swift               # Whisper or Parakeet
│   ├── ModelLoadFailure.swift          # The models a failed load could not bring into memory
│   ├── UpdateFeed.swift                # The bundle's appcast URL, when it has one and a public key
│   └── AccessibilityPermissionName.swift # Name System Settings shows for Accessibility on each macOS version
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
│   ├── AudioMuteService.swift          # Mutes the default output and unmutes that same device
│   ├── AudioOutputDevices.swift        # Seam for the output device, UID and mute calls
│   ├── CoreAudioOutputDevices.swift    # CoreAudio implementation of the seam
│   ├── TextInjectionService.swift      # Clipboard paste or simulated keypresses
│   ├── DeliveryFailure.swift           # Why a transcription was kept back from the focused app
│   ├── DeliveryDestination.swift       # Frontmost application and its focused element
│   ├── DestinationProbe.swift          # Seam for reading the current destination
│   ├── FocusedDestinationProbe.swift   # NSWorkspace and Accessibility implementation of the probe
│   ├── CapturedDestination.swift       # The destination read at stop, compared before each delivery step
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
│   ├── SoftwareUpdater.swift           # Seam for the updater: check now, can check, automatic checks
│   ├── SparkleUpdater.swift            # Sparkle's standard updater behind the seam
│   ├── ProxyDiagnostics.swift          # Console lines naming the proxy in use, without its address
│   ├── ErrorCode.swift                 # Domain and code that name an error in diagnostics
│   └── DiagnosticLog.swift             # ~/Library/Logs/Sottovoce.log and the console
├── UI/                  # SwiftUI and AppKit views
│   ├── MenuBar/                        # Popover, its status value and the menu bar glyph
│   ├── Theme/                          # Colour tokens shared by the popover, Settings, the glyph and the pill
│   ├── Components/                     # Keycaps, icon squares, logo, accent styles, progress bar, update controls
│   ├── ShortcutFormatter.swift         # Shortcut as keycaps
│   ├── Settings/                       # Settings window: one folder per pane
│   │   ├── Window/                     # Window layout, sidebar and pane list
│   │   └── Dictation/, Model/, Vocabulary/, Permissions/, About/
│   └── Overlay/                        # Floating dictation pill
└── Resources/           # App icon, copied into the .app by scripts/release.sh
```

## Composition

`AppDelegate` runs `LegacySettingsMigration` in `applicationWillFinishLaunching`, before anything reads a setting, and creates the one `AppDependencies` at the start of `applicationDidFinishLaunching`. `AppDependencies` builds the object graph and holds:

- `preferences` (`Preferences`): every user setting as a published property. Creating it writes nothing; each change is stored at once. `selectedModel` is saved only when the user picks a model, so an install that never picked one has no saved id. Without a saved id, or when the saved id is no longer offered, it is `ModelOption.defaultID(language:)` for the saved language, and the saved id is left as it was.
- `modelController` (`ModelController`), described below.
- `hotkeyManager` (`HotkeyManager`), the one owner of the shortcut and the keyboard tap, reading and saving the shortcut in the defaults the graph was built with.
- `clipboard` (`ClipboardWriter`) on the general pasteboard, shared by the text injection service and the menu's copy command.
- `permissionsService`, `audioService` and the `coordinator`. The engine is an `EngineSwitch` over a `WhisperEngine` and a `ParakeetEngine`, built here and nowhere else. It goes to `ModelController` and the coordinator; the text injection and mute services go to the coordinator only.
- `session` (`DictationSession`): the dictation state the views and controllers follow, `state`, `isStarting`, `errorMessage`, `deliveryFailure` and `lastTranscription`. `isBusy` and `busyChanges` tell whether a dictation relies on the model in memory, from the checks of its start until it returns to idle or ends in an error. It is built before `ModelController`, which follows it.
- `permissionRecovery` (`PermissionRecovery`), described under Permissions.
- `accessibilityPermissionName` (`AccessibilityPermissionName`), from the macOS major version `AppDelegate` reads from `ProcessInfo` and passes in: Accessibility, or Device Control and Data Access from macOS 27. It reaches the coordinator's permission error, `MenuBarStatus` (status line and row title) and the Permissions pane.
- `updates` (`UpdateController`), over the `SoftwareUpdater` `AppDelegate` passes in: a `SparkleUpdater` when the bundle has an `UpdateFeed`, nil otherwise. Described under Updates.
- `log` (`DiagnosticLog`), passed to `WhisperEngine`, `ParakeetEngine`, `ModelController`, `ProxyEnvironment` and `AppDelegate`.

It applies the proxy through `ProxyEnvironment` once at creation and again after every stored proxy edit (`Preferences.proxyEdits`).

Views receive their dependencies explicitly. `AppDelegate` injects `DictationSession`, `Preferences` and `ModelController` as environment objects, and passes `PermissionActions`, `PermissionsService`, `PermissionRecovery`, `ShortcutController` and the copy, Settings and Quit commands to the views that use them. `MenuBarView` observes the `ShortcutController` that Settings changes and shows its keycaps, and `OverlayController` the shortcut label through `HotkeyManager.shortcutString`. The popover's dictation strip shows the `OverlayModel` of `OverlayController`, so it follows the same levels, timer and cancel command as the pill.

## Interface

Each surface splits into a value that decides what is shown, a layout view that draws that value and holds no app state, and a thin view that builds the value from the live objects. Snapshot tests and previews render the layout views from plain values.

**Popover.** `MenuBarStatus` derives what the popover and the status item show from the session, the model controller, the language, the permissions and `PermissionRecovery.needsRelaunch`: the status line and its tone, the block under the header (hint, dictation strip, error or nothing), the model row, whether the permissions block shows, and two short messages. `sessionNotice`, under the block, comes from `DictationSession.deliveryFailure`: while the failure is the error on show it says where the text is, and once the session is idle it says what happened first; the status line reads Text kept back in the attention tone until the next recording starts, and the last transcription stays on show with its copy button. `ModelRow.notice` is a `ModelNotice` built from `ModelController.pendingModelID` and `loadFailure`: a waiting selection is drawn without the attention colour, a failed load with it. The block follows `DictationSession.state` alone, so an idle session shows no error even while `errorMessage` keeps the last detail. `PopoverContent` lays out a `MenuBarStatus` from `PopoverHeader`, `StateBlock`, `ModelStatusRow`, `PermissionsBlock`, `LastTranscriptionCard` and `PopoverMenuRow`. Above Settings… it draws a Check for Updates… row from `UpdateControls`, disabled while a check runs, and leaves the row out when the app has no updater. `MenuBarView` observes the session, preferences, model controller, `PermissionsService` and `PermissionRecovery` and builds the status on each change. `AppDelegate` recomputes the status when any of them changes and applies `GlyphAppearance` to the status item button: tint, dimming and the accessibility label. `MenuBarGlyph` draws the glyph in code.

**Settings.** `SettingsView` hosts `SettingsLayout`: a `SettingsSidebar` over `SettingsPane` and the selected pane. Each pane folder holds a layout view, a wired view and, where the pane decides anything, a state value:

| Pane | Layout | Wired by | State |
|---|---|---|---|
| Dictation | `DictationPane` | `DictationSettingsView` (`ShortcutController`, `Preferences`) | `DictationPaneState` |
| Model | `ModelPane` | `ModelSettingsView` (`ModelController`, `Preferences`, `DictationSession`) | `ModelListState` (rows, the waiting selection's row, the `ModelNotice` under the list), `ModelRowStatus` |
| Vocabulary | `VocabularyPane` | `VocabularySettingsView` (`Preferences`) | |
| Permissions | `PermissionsPane` | `PermissionsSettingsView` (`PermissionsService`, `PermissionRecovery`) | |
| About | `AboutPane`, `AboutUpdates` | `AboutView` (bundle icon, `AppVersion`, `UpdateController`) | `AppVersion`, `UpdateControls` |

`AppVersion` reads `CFBundleShortVersionString` and `CFBundleVersion`, and says `Development build` outside a bundle. `AboutView` loads the logo with `Bundle.main.image(forResource: "AppIcon")`. `AboutUpdates` draws the Check for Updates… button and the Check for updates automatically toggle under the privacy line, only when the app has an updater.

**Shared parts.** `UI/Components/` holds what the popover and Settings both draw: `AppLogo`, `IconSquare`, the keycaps (`Keycap`, `KeycapLabel`, `KeycapText`, `ShortcutKeys`, `KeycapMetrics`), `AccentButtonStyle`, `AccentIconLabelStyle` and `ModelProgressBar`. Colours come from `SottovoceColor` (`UI/Theme/`) and its `Color` counterparts prefixed `sv`; sizes from `PopoverMetrics`, `SettingsMetrics`, `KeycapMetrics` and `OverlayMetrics`.

## Transcription engine

`TranscriptionEngine` is the contract between the app and a speech recognizer:

- `isModelLoaded` and `loadedModelID` describe what is in memory. After a fallback the loaded id differs from the selected one.
- `loadProgress` is one stream of progress values from 0 to 1 for every load, ending at 0 on failure. `loadActivity` reports each attempt of the running load, a fallback included, as a `ModelLoadActivity`: the model it tries and whether that model's files are arriving from the network; an attempt starts and ends with no download. `ModelController` is the only consumer of both.
- `loadModel(id:)` returns when the load ends and is ignored while a model is loaded or another load runs. `unloadModel()` releases the model and reports no model from the moment it is called.
- `transcribe(_:)` takes a `TranscriptionRequest` (16 kHz `AudioData`, a language code where the empty string asks for detection, and the `Vocabulary` in the user's order) and returns trimmed text.

`WhisperEngine` implements it on WhisperKit. Download options, prompt token encoding, decoding flags and segment joining are private to it. A failed load leaves it empty. It reaches WhisperKit through an injected loader returning a `LoadedWhisperModel`, so tests run it on a fake model. The loader reports the download, which fills the progress up to 0.8 in whole percents through `RisingProgress`; a report below 1 counts as download activity, and a model already on disk reports 1 at most; WhisperKit reports nothing while it loads, so progress reaches 1 when the loaded model arrives.

`ParakeetEngine` implements it on FluidAudio for Parakeet Ultra. It reaches FluidAudio through an injected loader returning a `LoadedParakeetModel`; the real one is `FluidAudioParakeetModel`. FluidAudio reports progress once per component of a load, and `RisingProgress` turns it into one series that rises in whole percents and reaches 1 only when the load succeeds. Its download phase over at least one file counts as download activity; a model already on disk is reported as a download of no files and does not. The engine ignores the language of the request because the model detects it, and passes the vocabulary to FluidAudio's decode-time biasing. A failed load leaves it empty.

`EngineSwitch` implements the contract over both engines. It loads each id on the engine its catalog entry names, sends unloads and transcriptions to the engine of the last load, and when a model fails to load, loads `ModelOption.fallbackID(for:)` in its place, once. `ModelController` and `TranscriptionCoordinator` hold the switch as their only engine.

The model catalog lives in `ModelOption`, listed with the default first. Each option names its engine and whether it accepts a language choice. `defaultID(language:)` is Parakeet Ultra, or Whisper Turbo when the language is outside `parakeetLanguages`. `fallbackID(for:)` is Whisper Turbo for every model but Whisper Turbo itself, whose fallback is Parakeet Ultra, so either one covers for the other and a failed fallback ends the load. `ModelController` and `Preferences` receive or read it.

## Model loading

`ModelController` is the only caller that loads or unloads the engine's model. It publishes `isModelLoaded`, `loadedModelID`, `pendingModelID`, `loadFailure`, `loadProgress`, `loadingModelID` (the model asked for), `attemptedModelID` (the model the engine tries now, the fallback after a failure) and `isDownloading`, and runs one load at a time. `loadPhase` combines progress, attempt and download into a `ModelLoadPhase`: idle, loading the attempted model (from disk, or before its download reports), or downloading it with its progress. The popover and the Model pane show a percent only while downloading. `queuedModelID` is `pendingModelID` except when it names the model the load in flight is trying now, which the surfaces then show as loading; the wait itself stays, so a failed attempt is tried again. A model chosen again while its fallback loads shows as waiting and is tried once more after the fallback.

- `loadAtLaunch(microphoneGranted:)` is called by `AppDelegate` after the permission check, and loads nothing without the microphone. When a selection made meanwhile is loading or waiting, launch waits for it and loads nothing itself. `loadSelected()` loads the saved selection; `PermissionRecovery` calls it after a late Microphone grant.
- `isIdleWithoutModel` is true while no model is in memory, no load runs and no selection waits. A replacement counts from the moment `select(_:)` returns.
- `select(_:)` is called by the Model pane. It saves the choice at once. When the model is already in memory it does nothing more; otherwise it publishes the model as unloaded, unloads and loads the new one. A model of the other engine goes through the same steps.
- While a load runs or `DictationSession.isBusy` holds, a selection waits in `pendingModelID` and the model in memory stays, so a dictation transcribes with the model it started with. Once the load has ended and the session is idle or in an error, the last selection made meanwhile loads and the earlier ones are dropped; selecting the model in memory again clears the wait.
- `loadedModelID` is the id of the model in memory, published with `isModelLoaded` after every load. It differs from the saved selection after a fallback and while a selection waits; the selection stays saved.
- `loadFailure` is set when a load ends with no model in memory, which means the requested model and its fallback both failed (`ModelLoadFailure`, with the model names and a `message` for the user). The next load that ends with a model clears it.
- `currentOption` is the catalog entry of the model in memory when one is ready, and of the selected model otherwise. The Model pane reads it to enable the language picker, and marks the card of the model in memory with the checkmark.

## Dictation

`EventTap` creates the keyboard tap at the HID level, which sees events before system shortcuts, or at the session level when that fails, and needs the Accessibility permission. Inside the tap callback it lets events tagged by `KeyEventPoster` through, asks its handler whether to consume each other event, and enables itself again after the system disables it. `FnMonitor` holds a global and a local flagsChanged monitor and removes both together. The three are main actor types: the tap is installed on the main run loop, and its C callback is the one place that assumes main isolation. `HotkeyManager` owns one of each: `start()` installs the tap and, only with a HID tap and a Globe shortcut, the Fn monitors; switching to or from a Globe shortcut starts or removes them while a HID tap runs, and a shortcut chosen before the tap starts waits for it; starting the monitors again replaces the pair; `stop()` removes both and forgets a held key or Globe hotkey. It turns each tap event into a `HotkeyEvent`, and the monitors' modifier flags into whether Fn and other modifiers are held, and passes them to `HotkeyMatcher`, together with capture start and end, tap resets and new shortcuts. The matcher answers synchronously whether a tap event is consumed and which transition it caused; the manager logs the transition and runs `onKeyDown`, `onKeyUp` or `onCancel` later on the main queue, unless it has been released by then. `AppDelegate` sets the callbacks with weak references to the manager and the gesture controller, loads the saved shortcut and stops the manager when the app terminates; `PermissionRecovery` starts it after the launch permission check. `start()` returns whether the tap is installed, and `isMonitoring` tells the same at any time. A key shortcut claims a press only when exactly its Control, Option, Shift and Command are held, with or without Fn, and consumes its claimed press, repeats and release, and a release only when its press was. A Globe shortcut claims an Fn press under the same rule, from the tap or the Fn monitors, and an Fn press with other modifiers is claimed by neither until Fn is released. While it is held, another modifier pressed cancels it and one of its modifiers released ends it; either way neither claims it again until Fn is released. The tap consumes the release of an Fn press it claimed only while no modifier change carrying Fn has passed since, so other apps see Fn released whenever they saw it held. A modifier-only shortcut never consumes; a key or an extra modifier pressed while it is held cancels it and blocks it until every modifier is released. While it is held, or released with nothing since, any other input reports a cancel once and forgets it: a key pressed or released, a modifier key outside the shortcut (Fn/Globe and Caps Lock included), an Fn monitor report, a tap reset, a capture, `stop()` and a new shortcut. Its own modifier keys never interrupt it, whatever flags they carry. `HotkeyScenarios.commandOptionMatrix` plays each of these inputs against each state of the Command + Option gesture. During a capture nothing is consumed or reported, and modifiers still held when it ends block a modifier-only shortcut. A new shortcut cancels a hold in progress.

`HotkeyGesture` maps presses, releases and timeouts to start, stop and cancel actions. A key shortcut starts recording on its press. A modifier-only shortcut records nothing until its intent is clear: a first press starts once held for `chordHoldThreshold` (0.2 s), and the second press of a double tap starts on its clean release or after the same threshold, then latches. Any other input the matcher reports while the gesture is pending forgets it silently, so a shortcut such as Command + Option + D never mutes or records. `HotkeyGesture` documents these states. The controller's timer runs through an injected `schedule`, which tests replace with `ManualScheduler`. `HotkeyGestureController` schedules the double-tap deadline, carries out the actions through `DictationCommands` and follows `DictationSession.state` to keep the gesture in step with recordings started elsewhere.

`TranscriptionCoordinator` implements `DictationCommands`. It is created with the session, `DictationSettings` (readers for language, vocabulary, mute and delivery mode), a permission query, the engine, capture, mute and delivery services, and the sleep that times the error reset. It checks that a model is loaded and both permissions are granted, mutes the output when the preference asks for it, records, transcribes with the language and vocabulary read at that moment, and delivers the text with the delivery mode read after decoding. After a failed start, a cancel or a stop it restores the output whatever the preference says by then; `AppDelegate` defers termination through `QuitGate`, which answers once when `restoreSystemAudio()` returns or after 2 seconds, whichever comes first. `AudioMuteService` mutes the default output device only when it is unmuted, remembers that device by UID and unmutes exactly it, so a device that became the default meanwhile, a device muted by someone else and another device given the same id are left as they are. A device it fails to unmute stays remembered and the next restore tries it again, wherever it reconnects. The coordinator is the only writer of `DictationSession`: it publishes `state` before clearing `errorMessage`, sets `errorMessage` before an error `state`, and returns an error state to idle after 3 seconds while the detail stays. The session counter, the request made while a start is running, the transcription task and the error reset stay inside the coordinator. `OverlayController` receives the session, the same commands for pill clicks, the microphone levels from `AudioCaptureService.levelStream` and the preferences.

`AudioCaptureService` records one dictation at a time from an injected `AudioInput` and timestamps chunks with an injected clock reading. `MicrophoneInput`, the app's input, installs a 4096-frame tap on the `AVAudioEngine` input node and converts each buffer synchronously on the audio thread with `AudioConverter`, which copies 16 kHz mono input as it is and converts anything else; only `[Float]` leaves the tap. Each recording opens its own ordered chunk stream: the tap yields into it without blocking, and the actor reads it in delivery order. Stopping stops the input, closes the stream and waits until every chunk delivered before that is recorded; a chunk delivered afterwards is discarded and never reaches the next recording. `LevelMeter` turns the chunks into a level between -55 dB and -15 dB that rises at once, decays by 0.7 and is emitted at most every 40 ms. `levelStream` keeps only the newest unread level; stopping resets the meter and publishes 0.

`TextInjectionService` delivers the text. In paste mode it writes it through `ClipboardWriter`, waits 100 ms on its injected sleep and has `KeyEventPoster` press Command-V for 5 ms. In keypress mode it presses the `USKeyMap` key of each character the US layout covers and has `KeyEventPoster` type every other character as its UTF-16 text on virtual key 0, whole grapheme clusters included; each pair is held 2 ms with a 2 ms pause after it. `KeyEventPoster` builds both events before posting either, sets their modifier flags to exactly Command for the paste, Shift for a shifted key and none for every other key or typed character, tags them with `syntheticEventTag`, posts them to the HID tap and pauses with a blocking sleeper; when an event cannot be built it posts nothing for that key or character. Cancellation is checked before the copy, after the wait, before each character and after every destination check, never between a key-down and its key-up. Paste mode sends no key and throws `DeliveryFailure` when the board refuses the text or its change count moved after the clear that began the copy; the coordinator publishes it as `DictationSession.deliveryFailure` and `errorMessage`, and the text stays as `lastTranscription`. When a recording stops, or at the first stop requested while it was still starting, the coordinator reads the intended destination through its `DestinationProbe` (`FocusedDestinationProbe` in the app: the frontmost application and, where Accessibility exposes it, its focused element) into a `CapturedDestination`. The service asks it before the copy, right before Command-V and before each typed character; when the application or the focused element changed, it sends nothing more and throws `DeliveryFailure.destinationChanged`. When the focused element cannot be read on either side, the frontmost application alone decides.

## Settings and logs

- `SettingsWindowController` shows the Settings window and reuses it while it is visible.
- `ShortcutController` gives the Dictation pane the shortcut in use from `HotkeyManager`, its keycaps from `ShortcutFormatter`, `apply(_:)`, which the presets and the recorder both call, and the manager as the recorder's `ShortcutCaptureControl`. `HotkeyManager` rejects a modifier-only shortcut with fewer than two modifiers and keeps the current one.
- `ShortcutRecordingSession` holds one recording: `start` puts the manager in capture mode and installs the local key monitor, `stop` removes the monitor and ends the capture, each once per recording, and no decision is reported after `stop`. It turns each event into a `ShortcutCapture.Input` and reports the `ShortcutCapture.Decision`: pass, beep, cancel or accept a shortcut. A key is accepted with at least one modifier, and F1 to F20 and the Globe key also alone. Modifier events always reach the rest of the app; key events are consumed.
- `ShortcutRecorderNSView` draws the recorder and acts on the decisions. Leaving its window stops the recording, closing the window also cancels it, and `ShortcutRecorderField` tears it down when SwiftUI dismantles it, after which it starts no recording.
- `DiagnosticLog` appends timestamped lines to `~/Library/Logs/Sottovoce.log`; `report` also writes them to its injected console, which the app prints to standard output. `WhisperEngine` and `ProxyEnvironment` write their console lines through it too.
- Diagnostics carry counts, durations, model ids, categories and error types. Dictated text, vocabulary terms and proxy addresses stay out of the console, the log file and the unified log; `ProxyDiagnostics` names each proxy in use without its address. Each line starts with the name of the type that writes it.

## Permissions

`PermissionsService` checks the microphone and Accessibility permissions through injected system calls and publishes them. `checkAllPermissions()` runs at launch and from Check Again, and asks for the microphone while its status is undecided. `recheck()` reads both without asking and publishes only a change. `PermissionActions` offers the grant commands (System Settings link, Accessibility prompt), the refresh and `askAtLaunch`, which `AppDelegate` awaits once at launch: through `LaunchPermissionRequest` it runs `checkAllPermissions()`, so the Microphone prompt is answered first, then shows the Accessibility prompt when the app is not trusted. Later calls ask nothing, and `recheck()` never prompts. The popover stays closed at launch; the menu bar glyph shows a missing permission.

`recheck()` runs when the popover opens (`AppDelegate.togglePopover`) and, through `PermissionRechecks`, whenever the app becomes active or any of its windows becomes key, which covers the return from System Settings and the Settings window. Nothing polls. The popover and the Permissions pane observe `PermissionsService`, so a grant shows as soon as it is read.

`PermissionRecovery` starts what launch skipped. `AppDelegate` calls `begin()` after the launch check: it starts the shortcut when Accessibility is granted, then follows both permissions. When Microphone goes from missing to granted and `ModelController.isIdleWithoutModel`, it calls `loadSelected()`. When Accessibility goes from missing to granted and the tap is not installed, it calls `HotkeyManager.start()` once. `needsRelaunch` is true while Accessibility is granted and the last start failed; the popover then says `Needs a restart` and both surfaces show the note to quit and reopen Sottovoce. Revoking Accessibility clears it. `EventTap` checks `AXIsProcessTrusted()` before each creation, and that call reads the current trust, so a start after the grant reaches `CGEvent.tapCreate`. Whether the system accepts that tap in the same process has not been observed on a real grant; when it refuses, `needsRelaunch` turns on.
## Updates

Sparkle 2 updates the app in place from GitHub Releases. `scripts/release.sh` writes `SUFeedURL` (`https://github.com/exSnake/sottovoce/releases/latest/download/appcast.xml`), `SUPublicEDKey`, `SUEnableAutomaticChecks` and `SUAllowsAutomaticUpdates` set to false into Info.plist when `SPARKLE_PUBLIC_KEY` is set. Installing an update always asks the user.

`UpdateFeed` reads those keys and exists only for an `.app` bundle with an https feed URL and a public key. `SparkleUpdater(bundle:)` returns nil without one, so under `swift run`, in an ad hoc build without the key and in tests Sparkle never starts. `UpdateController` wraps the optional `SoftwareUpdater`: it publishes `canCheckForUpdates` from the updater, writes `automaticallyChecksForUpdates` through to it (Sparkle stores the value), and gives the views `UpdateControls`, nil without an updater. `AppDelegate` closes the popover before a check, since Sparkle shows its own windows.

The release script embeds `Sparkle.framework` from the build products in `Contents/Frameworks` with `ditto`, which keeps its symlinks; the executable finds it through the `@executable_path/../Frameworks` rpath set in `Package.swift`. It signs Sparkle first, part by part as Sparkle documents: `Installer.xpc`, `Downloader.xpc` with its entitlements preserved, `Autoupdate`, `Updater.app`, then the framework. The rest of the nested code follows deepest first, then the app. With a Developer ID signature, after the DMG is final, `generate_appcast` from `.build/artifacts/sparkle/Sparkle/bin` writes `dist/appcast.xml` for that one DMG, with the download URL of the release tag and a link to its release page; the script checks it has one item, the expected URL, the DMG's length, a `sparkle:edSignature` that the app's `SUPublicEDKey` verifies over the DMG's bytes (`scripts/verify_ed_signature.swift`) and the version. The generator runs with tracing off, so the private key stays out of a `bash -x` log. Each release uploads `appcast.xml` next to the DMG, so the feed URL never changes. In CI, `scripts/release_gate.sh` publishes only when the release holds neither file and fails when it holds one of them. Without a published release it reads the one draft with the tag from the paginated release list, and fails on several drafts or any lookup error; `scripts/test_release_gate.sh` runs its cases against a `gh` stub.

## Tests

`swift test` runs the suite in `Tests/SottovoceTests/`. Tests use the fakes in `Support/` and never touch the real defaults domain, the process environment, the pasteboard, event taps, output mute, on-screen windows, WhisperKit or FluidAudio model loading. `SOTTOVOCE_E2E=1 swift test --filter ParakeetEndToEndTests` downloads Parakeet Ultra into a temporary directory and transcribes an Italian and an English sentence spoken by the system voices. `IsolatedDefaults` gives each test a defaults suite in a temporary directory, and `DictationHarness` runs the coordinator on fakes, with `ManualSleeper` in place of the error reset delay. `HotkeyScenarios` scripts tap events, Fn monitor flags, captures, tap resets and rebinding through `HotkeyManager`, and `HeldModifiers` stands in for the keyboard state read when a capture ends. Delivery tests write a private named pasteboard or a `FakePasteboard`, and record key events, blocking pauses and the paste wait in `PostedKeyEvents` instead of posting or sleeping. `FakeInputSystem` gives `EventTap` and `FnMonitor` a fake trust check, Mach ports in place of taps and numbered monitor tokens, and runs the tap callback as the system would. `FakeAudioInput` hands chunks to `AudioCaptureService` in place of the microphone, also through the handler of a recording already stopped, and `SteppingClock` gives it clock readings that move only when a test advances them and announces each one, so a test waits for a chunk to be handled without sleeping. `FakeAudioOutputDevices` gives `AudioMuteService` output devices in memory whose default a test can switch and that a test can unplug and plug back under another id. `AudioConverter` tests convert synthetic PCM buffers and never open an audio device. `FakeLocalMonitor` and `CaptureControlSpy` stand in for the recorder's key monitor and the manager's capture mode. `FakeSoftwareUpdater` holds the updater's settings in memory and counts checks, so no test starts Sparkle. `LineSink` collects console and log lines, so privacy tests can assert that a sentinel secret given as vocabulary, transcript or proxy address, or carried by a load error, appears in none of them.

Snapshot tests render views offscreen and write PNG files for review; they are skipped unless `SOTTOVOCE_SNAPSHOTS` names an output directory: `SOTTOVOCE_SNAPSHOTS=/tmp/snapshots swift test --filter Snapshot`. `SnapshotRenderer.write(_:name:)` hosts any view in a borderless offscreen window and writes `<name>-light.png` and `<name>-dark.png` at the size the view fits. `PopoverSnapshotTests.cases` lists one popover state per line as a file name and a `MenuBarStatus.fixture(...)`, whose arguments default to a ready app with Whisper Large v3 Turbo, so a new state is one more line. `SettingsSnapshotTests.cases` does the same for the panes at the default window size, each line naming the pane and building its layout view from plain values. The pulsing recording dot does not appear in the offscreen render.

## Dependencies

- [WhisperKit](https://github.com/argmaxinc/argmax-oss-swift) (Argmax SDK 1.1.1+): on-device Whisper transcription with CoreML
- [FluidAudio](https://github.com/FluidInference/FluidAudio) (0.18.7+): on-device Parakeet transcription with CoreML
- [Sparkle](https://github.com/sparkle-project/Sparkle) (2.11.0+): in-place updates from the appcast on GitHub Releases; its binary target also ships `generate_appcast` and `sign_update`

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

Edit `Shortcut.default` in `Models/Shortcut.swift`, and keep it first in `ShortcutPreset.all`. The default is `Command+Option` held together, a modifier-only shortcut. It applies to users with no saved shortcut; a shortcut chosen in Settings is saved and kept.

### Debugging Transcription

`WhisperEngine` creates WhisperKit with `verbose: false` and `logLevel: .none`, since the SDK logs prompts and decoded text publicly. Load outcomes are also appended to `~/Library/Logs/Sottovoce.log`. Both engines name a failed load by its error domain and code.

## Troubleshooting

| Issue | Solution |
|-------|----------|
| Hotkey not working | Check Accessibility permission in System Settings (on macOS 27: Device Control and Data Access); if the popover says Needs a restart, quit and reopen |
| No audio captured | Check Microphone permission |
| Text not injected | Check Accessibility access (on macOS 27: Device Control and Data Access) and try Simulate keypresses |
| Model load fails | Check network for first download, then cached locally |

### Text Injection Notes

- The default mode writes to the general pasteboard and sends Command + V.
- Simulated keypresses use the US key codes for the characters that layout covers and send every other character as Unicode text.
- Test in various apps: TextEdit, Safari, VS Code, Terminal
