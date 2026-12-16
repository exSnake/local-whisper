import SwiftUI

struct ShortcutRecorderView: View {
    @Binding var isRecording: Bool
    @ObservedObject var shortcuts: ShortcutController

    var body: some View {
        ZStack {
            if isRecording {
                ShortcutRecorderField(isRecording: $isRecording, shortcuts: shortcuts)
            } else {
                HStack(spacing: 4) {
                    ForEach(Array(shortcuts.keycaps.enumerated()), id: \.offset) { index, keycap in
                        if index > 0 {
                            Text("+")
                                .foregroundStyle(.secondary)
                        }
                        KeyCap(keycap)
                    }
                }
            }
        }
    }
}
