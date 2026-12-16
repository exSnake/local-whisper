import SwiftUI

/// The model list, the transcription language and a short message about the model.
struct ModelPane: View {
    let state: ModelListState
    @Binding var language: String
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
                    if let notice = state.notice {
                        Text(notice.text)
                            .font(.caption)
                            .foregroundStyle(notice.needsAttention ? Color.svWarning : Color.primary)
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
