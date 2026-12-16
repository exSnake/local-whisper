import SwiftUI

/// One vocabulary word with its remove button.
struct WordRow: View {
    let term: String
    let remove: () -> Void

    var body: some View {
        HStack {
            Text(term)
            Spacer()
            Button(action: remove) {
                Image(systemName: "minus.circle")
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help("Remove")
            .accessibilityLabel("Remove \(term)")
        }
        .frame(minHeight: SettingsMetrics.wordRowHeight - 12)
    }
}
