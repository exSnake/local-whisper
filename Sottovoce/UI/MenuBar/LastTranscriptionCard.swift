import SwiftUI

/// The last transcription with a button that copies it.
struct LastTranscriptionCard: View {
    let text: String
    let copy: (String) -> Void
    @State private var copied = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                PopoverSectionTitle(text: "Last transcription")
                Spacer()
                if copied {
                    Text("Copied")
                        .font(.system(size: PopoverMetrics.statusSize, weight: .medium))
                        .foregroundStyle(Color.svAccent)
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
        copy(text)
        withAnimation(reduceMotion ? nil : .default) { copied = true }
        Task {
            try? await Task.sleep(for: .seconds(PopoverMetrics.copiedDuration))
            withAnimation(reduceMotion ? nil : .default) { copied = false }
        }
    }
}
