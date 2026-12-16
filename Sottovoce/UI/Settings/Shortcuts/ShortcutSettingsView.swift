import SwiftUI
import Carbon.HIToolbox

struct ShortcutSettingsView: View {
    @ObservedObject var shortcuts: ShortcutController
    @State private var isRecording = false
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Keyboard Shortcuts")
                        .font(.title2)
                        .fontWeight(.semibold)
                    Text("Configure how you trigger voice transcription.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                
                VStack(alignment: .leading, spacing: 12) {
                    Text("Recording Shortcut")
                        .font(.headline)
                    
                    HStack(spacing: 16) {
                        ShortcutRecorderView(isRecording: $isRecording, shortcuts: shortcuts)
                        
                        Spacer()
                        
                        if !isRecording {
                            Button("Change") {
                                isRecording = true
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                    .padding()
                    .background(Color(nsColor: .controlBackgroundColor))
                    .cornerRadius(12)
                    
                    Text("Hold to record, release to transcribe. Double-tap to record hands-free, press again to stop.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                
                VStack(alignment: .leading, spacing: 12) {
                    Text("Quick Presets")
                        .font(.headline)
                    
                    HStack(spacing: 12) {
                        PresetShortcutButton(
                            label: "🌐 Globe Key",
                            shortcut: Shortcut(keyCode: UInt16(kVK_Function), modifiers: []),
                            shortcuts: shortcuts,
                            isRecommended: true
                        )
                        
                        PresetShortcutButton(
                            label: "⌃⇧Space",
                            shortcut: Shortcut(keyCode: UInt16(kVK_Space), modifiers: [.maskControl, .maskShift]),
                            shortcuts: shortcuts
                        )
                    }
                    
                    HStack(spacing: 12) {
                        PresetShortcutButton(
                            label: "⌥Space",
                            shortcut: Shortcut(keyCode: UInt16(kVK_Space), modifiers: [.maskAlternate]),
                            shortcuts: shortcuts
                        )
                        
                        PresetShortcutButton(
                            label: "Fn+F5",
                            shortcut: Shortcut(keyCode: UInt16(kVK_F5), modifiers: []),
                            shortcuts: shortcuts
                        )
                        
                        PresetShortcutButton(
                            label: "⌥⌘",
                            shortcut: Shortcut(keyCode: nil, modifiers: [.maskAlternate, .maskCommand]),
                            shortcuts: shortcuts
                        )
                    }
                    
                    VStack(alignment: .leading, spacing: 8) {
                        Label("To use the 🌐 Globe Key", systemImage: "info.circle")
                            .font(.caption)
                            .fontWeight(.medium)
                        
                        Text("1. Open System Settings → Keyboard\n2. Set \"Press 🌐 key to\" → \"Do Nothing\"\n3. Select \"🌐 Globe Key\" above")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(12)
                    .background(Color.orange.opacity(0.1))
                    .cornerRadius(8)
                }
                
                VStack(alignment: .leading, spacing: 12) {
                    Text("How to Use")
                        .font(.headline)
                    
                    VStack(alignment: .leading, spacing: 16) {
                        InstructionRow(number: 1, text: "Press and hold the shortcut keys")
                        InstructionRow(number: 2, text: "Speak clearly into your microphone")
                        InstructionRow(number: 3, text: "Release the keys to transcribe")
                        InstructionRow(number: 4, text: "Text is automatically pasted")
                    }
                    .padding()
                    .background(Color(nsColor: .controlBackgroundColor))
                    .cornerRadius(12)
                }
                
                Spacer()
            }
            .padding(24)
        }
    }
}
