import SwiftUI

/// The round xmark that cancels a dictation, on the indicator pill and the popover strip.
struct CancelDictationButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.system(size: 8, weight: .bold))
                .foregroundStyle(Color.white.opacity(0.85))
                .frame(width: OverlayMetrics.closeButtonSize, height: OverlayMetrics.closeButtonSize)
                .background(Circle().fill(Color.white.opacity(0.16)))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Cancel dictation")
    }
}
