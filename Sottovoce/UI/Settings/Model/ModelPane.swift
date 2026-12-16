import SwiftUI

/// The model list, the transcription language and a short status message about the model.
struct ModelPane: View {
    let state: ModelListState
    @Binding var language: String
    /// A short message about the model, shown under the list when present.
    let statusMessage: String?
    let select: (String) -> Void

    var body: some View {
        Form {
            Section {
                ForEach(state.rows) { row in
                    ModelRow(row: row) { select(row.id) }
                }
            } header: {
                Text("Model")
            } footer: {
                VStack(alignment: .leading, spacing: 4) {
                    if let statusMessage {
                        Text(statusMessage)
                            .font(.caption)
                            .foregroundStyle(.primary)
                    }
                    Text("Each model downloads once from Hugging Face, then runs offline.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            Section {
                Picker("Language", selection: $language) {
                    Text(LanguageChoice.english.name).tag(LanguageChoice.english.code)
                    Text(LanguageChoice.detect.name).tag(LanguageChoice.detect.code)
                    Divider()
                    ForEach(LanguageChoice.others) { choice in
                        Text(choice.name).tag(choice.code)
                    }
                }
                .disabled(!state.acceptsLanguageChoice)
            } footer: {
                if let note = state.languageNote {
                    Text(note)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .formStyle(.grouped)
    }
}
