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
        /// The model's files are arriving, with its load `percent` done.
        case downloading(percent: Int)
        /// The model is loading from disk, or its download has not reported yet.
        case loading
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

    /// `selectedID` is the saved choice, `loadedID` the model in memory when `isModelLoaded`, `loadPhase`
    /// the load in flight, `pendingID` the selection waiting to load, and `current` the model whose
    /// language rule applies.
    init(
        catalog: [ModelOption],
        selectedID: String,
        loadedID: String?,
        isModelLoaded: Bool,
        loadPhase: ModelLoadPhase = .idle,
        pendingID: String? = nil,
        current: ModelOption?,
        notice: ModelNotice? = nil
    ) {
        let inMemory = isModelLoaded ? loadedID : nil
        rows = catalog.map { option in
            let status: Status
            if option.id == inMemory {
                status = .loaded
            } else if option.id == pendingID {
                status = .pending
            } else {
                status = Self.status(of: option, in: loadPhase)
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

    private static func status(of option: ModelOption, in phase: ModelLoadPhase) -> Status {
        switch phase {
        case .downloading(let loading, let progress) where loading.id == option.id:
            .downloading(percent: Int((progress * 100).rounded(.down)))
        case .loading(let loading) where loading.id == option.id:
            .loading
        default:
            .none
        }
    }
}
