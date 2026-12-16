/// What the Model pane shows: one row per model, and whether the language can be picked.
struct ModelListState: Equatable {
    /// One model in the list.
    struct Row: Identifiable, Equatable {
        let id: String
        let name: String
        let description: String
        let size: String
        /// Whether the model is the saved choice.
        let isSelected: Bool
        let status: Status
    }

    /// What a row says about the model in memory.
    enum Status: Equatable {
        case none
        /// The model is in memory.
        case loaded
        /// The saved choice is loading, `percent` done.
        case loading(percent: Int)
        /// The saved choice waits for the dictation in progress or the running load to end.
        case pending
    }

    let rows: [Row]
    /// Whether the language picker is enabled.
    let acceptsLanguageChoice: Bool
    /// Said under the disabled picker: the model in use detects the language.
    let languageNote: String?
    /// Said under the list: the selection waiting to load, or why the last load left no model.
    let notice: ModelNotice?

    /// `selectedID` is the saved choice, `loadedID` the model in memory when `isModelLoaded`, `loadProgress`
    /// the running load from 0 to 1, `pendingID` the selection waiting to load, and `current` the model whose
    /// language rule applies.
    init(
        catalog: [ModelOption],
        selectedID: String,
        loadedID: String?,
        isModelLoaded: Bool,
        loadProgress: Double,
        pendingID: String? = nil,
        current: ModelOption?,
        notice: ModelNotice? = nil
    ) {
        let inMemory = isModelLoaded ? loadedID : nil
        let isLoading = inMemory != selectedID && pendingID != selectedID && loadProgress > 0 && loadProgress < 1
        rows = catalog.map { option in
            let status: Status
            if option.id == inMemory {
                status = .loaded
            } else if option.id == pendingID {
                status = .pending
            } else if option.id == selectedID && isLoading {
                status = .loading(percent: Int((loadProgress * 100).rounded(.down)))
            } else {
                status = .none
            }
            return Row(
                id: option.id,
                name: option.name,
                description: option.description,
                size: option.size,
                isSelected: option.id == selectedID,
                status: status
            )
        }
        acceptsLanguageChoice = current?.acceptsLanguageChoice ?? true
        languageNote = acceptsLanguageChoice ? nil : current.map { "\($0.name) detects the language of each recording." }
        self.notice = notice
    }
}
