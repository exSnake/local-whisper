import SwiftUI

/// A short message from the dictation session or the model controller, with a warning sign when it
/// reports a problem and a clock otherwise.
struct StatusNotice: View {
    let text: String
    var attention = true

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            Image(systemName: attention ? "exclamationmark.triangle.fill" : "clock")
                .foregroundStyle(attention ? Color.orange : Color.secondary)
                .accessibilityHidden(true)
            Text(text)
                .foregroundStyle(attention ? Color.svWarning : Color.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.system(size: PopoverMetrics.statusSize))
    }
}
