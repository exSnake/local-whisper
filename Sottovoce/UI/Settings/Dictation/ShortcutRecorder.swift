import SwiftUI

/// The shortcut field: shows the shortcut in use, and listens for a new one after a click.
/// `captureField` records the keys while listening.
struct ShortcutRecorder<CaptureField: View>: View {
    let keycaps: [Keycap]
    @Binding var isCapturing: Bool
    let captureField: CaptureField

    var body: some View {
        HStack(spacing: 4) {
            Button { isCapturing = true } label: {
                Group {
                    if isCapturing {
                        Text("Press a shortcut")
                            .foregroundStyle(.secondary)
                    } else {
                        ShortcutKeys(keycaps: keycaps)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Shortcut")
            .accessibilityValue(isCapturing ? "Press a shortcut" : keycaps.map(\.spokenName).joined(separator: " "))
            .accessibilityHint("Records a new shortcut")
            if isCapturing {
                Button { isCapturing = false } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Cancel")
            }
        }
        .padding(.horizontal, 4)
        .frame(width: SettingsMetrics.recorderWidth, height: SettingsMetrics.recorderHeight)
        .background(
            RoundedRectangle(cornerRadius: SettingsMetrics.recorderRadius, style: .continuous)
                .fill(Color(nsColor: .textBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: SettingsMetrics.recorderRadius, style: .continuous)
                .strokeBorder(isCapturing ? Color.svAccent : Color(nsColor: .separatorColor), lineWidth: isCapturing ? 2 : 0.5)
        )
        .background { if isCapturing { captureField } }
    }
}
