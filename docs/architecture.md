# Architecture

## Project Structure

```
Sottovoce/
├── App/                 # App entry point, delegate, global state
├── UI/                  # SwiftUI views (menu bar, settings)
│   └── Overlay/         # Floating dictation indicator
│       ├── OverlayController.swift   # Panel lifecycle, clicks and dragging
│       ├── OverlayModel.swift        # View state and callbacks
│       ├── OverlayPanel.swift        # Nonactivating window
│       ├── OverlayHostingView.swift  # Hover tracking and first click
│       ├── OverlayPillView.swift     # Level meter, status and cancel button
│       ├── OverlayBlurView.swift     # Background blur
│       ├── OverlayMetrics.swift      # Sizes and animation timing
│       └── OverlayPlacement.swift    # Screen, edge and saved position
├── Services/            # Core services
│   ├── AudioCaptureService    # AVAudioEngine-based recording
│   ├── TranscriptionService   # WhisperKit integration
│   ├── TextInjectionService   # Clipboard paste or simulated keypresses
│   ├── HotkeyManager          # Global key and modifier events
│   └── PermissionsService     # macOS permission handling
├── Coordinators/        # Workflow orchestration
│   ├── HotkeyGesture.swift
│   ├── HotkeyGestureController.swift
│   └── TranscriptionCoordinator.swift
├── Models/              # Data models
└── Resources/           # Assets, Info.plist
```

## Core Components

### AppState (`App/AppState.swift`)
Global state container that holds all services and application state. Uses `@MainActor` for UI safety.

### TranscriptionCoordinator (`Coordinators/`)
`HotkeyGesture` maps presses, releases and timeouts to recording actions. `HotkeyGestureController` schedules the double-tap deadline and follows recording state in `AppState`.

`TranscriptionCoordinator` handles recording, cancellation, transcription and text insertion. `OverlayController` routes clicks to the same coordinator and reads microphone levels from `AudioCaptureService.levelStream`.

### Services

| Service | Purpose |
|---------|---------|
| `AudioCaptureService` | AVAudioEngine-based 16kHz mono recording |
| `TranscriptionService` | WhisperKit wrapper for model loading and transcription |
| `TextInjectionService` | Clipboard paste or simulated keypresses |
| `PermissionsService` | macOS permission handling (mic, accessibility) |

## Key Patterns

- **Actor isolation**: Services use Swift actors for thread safety
- **@MainActor**: UI-related code (AppState, Coordinator, Views)
- **Dependency injection**: Services configured via AppState

## Dependencies

- [WhisperKit](https://github.com/argmaxinc/argmax-oss-swift) (Argmax SDK 1.1.1++) - On-device Whisper transcription with CoreML
- [MLX Swift LM](https://github.com/ml-explore/mlx-swift-lm) (3.31.3) - Local tag extraction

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

1. Add a published property to `AppState` and persist it in `UserDefaults`
2. Add UI in `SettingsView.swift`
3. Use in relevant service

### Changing the Default Shortcut

Edit the default key code and modifiers in `Services/HotkeyManager.swift`. The default is `Control+Shift+Space`.

### Debugging Transcription

Enable verbose logging in `TranscriptionService`:

```swift
let config = WhisperKitConfig(..., verbose: true)
```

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
