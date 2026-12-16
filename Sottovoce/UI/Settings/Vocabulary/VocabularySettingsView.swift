import SwiftUI

/// The Vocabulary pane wired to the saved vocabulary.
struct VocabularySettingsView: View {
    @EnvironmentObject var preferences: Preferences
    @State private var newWord = ""

    var body: some View {
        VocabularyPane(terms: preferences.vocabulary.terms, newWord: $newWord, add: add, remove: remove)
    }

    private func add() {
        guard let term = Vocabulary.term(from: newWord) else { return }
        if let updated = preferences.vocabulary.adding(term) {
            withAnimation { preferences.vocabulary = updated }
        }
        newWord = ""
    }

    private func remove(at index: Int) {
        withAnimation { preferences.vocabulary = preferences.vocabulary.removing(at: index) }
    }
}
