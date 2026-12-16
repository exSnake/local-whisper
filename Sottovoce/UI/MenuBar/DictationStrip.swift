import SwiftUI

/// The dictation capsule of the popover, built like the on-screen pill from the same indicator model.
struct DictationStrip: View {
    enum Content: Equatable {
        case recording
        case transcribing
        case error(String)
    }

    let content: Content
    @ObservedObject var indicator: OverlayModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: PopoverMetrics.stripSpacing) {
            items
            Spacer(minLength: 0)
            if !isError {
                CancelDictationButton { indicator.onCancel?() }
            }
        }
        .font(.system(size: OverlayMetrics.fontSize, weight: .medium))
        .foregroundStyle(isError ? Color.svStripErrorText : Color.svStripForeground)
        .padding(.leading, PopoverMetrics.stripLeadingPadding)
        .padding(.trailing, PopoverMetrics.stripTrailingPadding)
        .frame(height: PopoverMetrics.stripHeight)
        .background(background)
        .environment(\.colorScheme, .dark)
    }

    private var isError: Bool {
        if case .error = content { return true }
        return false
    }

    @ViewBuilder
    private var items: some View {
        switch content {
        case .recording:
            RecordingDot(animated: !reduceMotion)
            LevelBars(levels: indicator.levels, vertical: false, animated: !reduceMotion)
            if let start = indicator.recordingStartedAt {
                ElapsedTime(start: start)
            }
        case .transcribing:
            ActivityDots(vertical: false, animated: !reduceMotion)
            Text("Transcribing")
                .foregroundStyle(Color.white.opacity(0.8))
        case .error(let message):
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Color.svStripErrorGlyph)
                .accessibilityHidden(true)
            Text(message)
                .lineLimit(1)
                .truncationMode(.tail)
        }
    }

    private var background: some View {
        ZStack {
            Capsule().fill(Color.black)
            OverlayBlurView().clipShape(Capsule())
            Capsule().fill(isError ? Color.svStripErrorTint : Color.svStripTint(opacity: PopoverMetrics.stripTintOpacity))
            Capsule().strokeBorder(isError ? Color.svStripErrorStroke : Color.white.opacity(0.16), lineWidth: 0.5)
        }
    }
}
