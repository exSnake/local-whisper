import SwiftUI

/// The words the model is told to spell as written, with a field to add one.
struct VocabularyPane: View {
    let terms: [String]
    @Binding var newWord: String
    let add: () -> Void
    let remove: (Int) -> Void

    var body: some View {
        Form {
            Section {
                HStack(spacing: 8) {
                    TextField("Word or phrase", text: $newWord, prompt: Text("Add a word or phrase"))
                        .textFieldStyle(.roundedBorder)
                        .labelsHidden()
                        .onSubmit(add)
                    Button("Add", action: add)
                        .disabled(Vocabulary.term(from: newWord) == nil)
                }
                if terms.isEmpty {
                    VocabularyEmptyState()
                } else {
                    ForEach(Array(terms.enumerated()), id: \.offset) { index, term in
                        WordRow(term: term) { remove(index) }
                    }
                }
            } footer: {
                Text("Names and terms to spell your way. The model receives them as spelling hints. Write each one with the capitalization you want.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .formStyle(.grouped)
    }
}
