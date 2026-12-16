import SwiftUI

/// The Dictation pane wired to the shortcut controller and the saved preferences.
struct DictationSettingsView: View {
    @EnvironmentObject var preferences: Preferences
    @ObservedObject var shortcuts: ShortcutController
    @Environment(\.openURL) private var openURL
    @State private var isCapturing = false

    private static let keyboardSettings = URL(string: "x-apple.systempreferences:com.apple.Keyboard-Settings.extension")!

    var body: some View {
        DictationPane(
            state: DictationPaneState(shortcut: shortcuts.shortcut, keycaps: shortcuts.keycaps, isCapturing: isCapturing),
            isCapturing: $isCapturing,
            muteSpeakers: $preferences.muteAudioWhileRecording,
            showIndicator: $preferences.showOverlayIndicator,
            typeEachCharacter: $preferences.useSimulateKeypresses,
            captureField: ShortcutRecorderField(isRecording: $isCapturing, shortcuts: shortcuts),
            applyPreset: shortcuts.apply,
            openKeyboardSettings: { openURL(Self.keyboardSettings) }
        )
    }
}
