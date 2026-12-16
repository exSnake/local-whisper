import SwiftUI

/// A short message from the dictation session or the model controller.
struct StatusNotice: View {
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
                .accessibilityHidden(true)
            Text(text)
                .foregroundStyle(Color.svWarning)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.system(size: PopoverMetrics.statusSize))
    }
}
