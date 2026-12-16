import SwiftUI

/// The small dot before the status line, coloured by the status tone.
struct StatusDot: View {
    let tone: MenuBarStatus.Tone

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: PopoverMetrics.statusDotSize, height: PopoverMetrics.statusDotSize)
            .accessibilityHidden(true)
    }

    private var color: Color {
        switch tone {
        case .ready, .transcribing: return .svAccent
        case .busy: return .secondary
        case .recording: return .svRecord
        case .attention: return .orange
        }
    }
}
