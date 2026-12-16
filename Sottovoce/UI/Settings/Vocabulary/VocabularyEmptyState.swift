import SwiftUI

/// Shown in place of the word list while the vocabulary is empty.
struct VocabularyEmptyState: View {
    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "character.book.closed")
                .font(.system(size: 26))
                .foregroundStyle(.secondary)
            Text("No words yet")
                .font(.headline)
            Text("Add names, brands and terms the model gets wrong.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .accessibilityElement(children: .combine)
    }
}
