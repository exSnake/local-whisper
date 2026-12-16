import SwiftUI

/// The shortcut and its gestures, the recording options and how text is inserted.
struct DictationPane<CaptureField: View>: View {
    let state: DictationPaneState
    @Binding var isCapturing: Bool
    @Binding var muteSpeakers: Bool
    @Binding var showIndicator: Bool
    @Binding var typeEachCharacter: Bool
    let captureField: CaptureField
    let applyPreset: (Shortcut) -> Void
    let openKeyboardSettings: () -> Void

    var body: some View {
        Form {
            Section {
                LabeledContent("Shortcut") {
                    HStack(spacing: 8) {
                        ShortcutRecorder(keycaps: state.keycaps, isCapturing: $isCapturing, captureField: captureField)
                        PresetsMenu(current: state.currentPreset, apply: applyPreset)
                    }
                }
                LabeledContent("Hold", value: "Talk while held. Release to insert.")
                LabeledContent("Double-tap", value: "Record hands-free. Press again to finish.")
                LabeledContent("Single tap", value: "Cancels if no second press follows.")
            } header: {
                Text("Shortcut")
            } footer: {
                footer
            }
            Section("Recording") {
                Toggle(isOn: $muteSpeakers) {
                    Text("Mute speakers while recording")
                    Text("Stops the microphone picking up sound your Mac plays.")
                }
                Toggle(isOn: $showIndicator) {
                    Text("Show on-screen indicator")
                    Text("Drag it to the left, bottom or right edge of the screen.")
                }
            }
            .toggleStyle(.switch)
            Section("Insert text") {
                Picker("Insert text", selection: $typeEachCharacter) {
                    InsertTextOption(title: "Paste", detail: "Copies the text to the clipboard, then presses ⌘V.")
                        .tag(false)
                    InsertTextOption(title: "Type each character", detail: "For apps that ignore ⌘V, such as Emacs and some terminals.")
                        .tag(true)
                }
                .pickerStyle(.radioGroup)
                .labelsHidden()
            }
        }
        .formStyle(.grouped)
    }

    @ViewBuilder
    private var footer: some View {
        switch state.footer {
        case .none:
            EmptyView()
        case .captureHint:
            Text("Use a key with modifiers, a function key alone, or two or more modifiers alone such as ⌥⌘. Esc cancels.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        case .globeNote:
            GlobeKeyNote(openKeyboardSettings: openKeyboardSettings)
        }
    }
}
