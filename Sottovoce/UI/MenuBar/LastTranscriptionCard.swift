import SwiftUI

/// The last transcription with a button that copies it and says whether the copy worked.
struct LastTranscriptionCard: View {
    let text: String
    let copy: (String) -> CopyFeedback
    @State private var feedback: CopyFeedback?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                PopoverSectionTitle(text: "Last transcription")
                Spacer()
                if let feedback {
                    Text(feedback.text)
                        .font(.system(size: PopoverMetrics.statusSize, weight: .medium))
                        .foregroundStyle(feedback.needsAttention ? Color.svWarning : Color.svAccent)
                        .padding(.horizontal, 2)
                        .transition(.opacity)
                }
            }
            HStack(alignment: .top, spacing: 8) {
                Text(text)
                    .font(.system(size: PopoverMetrics.titleSize))
                    .lineLimit(4)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
                Spacer(minLength: 0)
                Button(action: copyText) {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help("Copy")
                .accessibilityLabel("Copy")
            }
            .popoverCard()
        }
    }

    private func copyText() {
        let result = copy(text)
        withAnimation(reduceMotion ? nil : .default) { feedback = result }
        Task {
            try? await Task.sleep(for: .seconds(PopoverMetrics.copiedDuration))
            withAnimation(reduceMotion ? nil : .default) { feedback = nil }
        }
    }
}
