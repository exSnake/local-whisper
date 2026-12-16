/// A short message about the model controller, shown in the popover's model row and under the
/// Model pane's list.
enum ModelNotice: Equatable {
    /// The selected model waits for the dictation in progress, or for the running load, to end.
    case pending(modelName: String, afterDictation: Bool)
    /// The last load ended with no model in memory.
    case failed(ModelLoadFailure)

    /// `pendingID` is the selection waiting to load, named from `catalog`. `dictationIsBusy` tells whether
    /// a dictation holds it back. A waiting selection is shown before a failure.
    init?(pendingID: String?, catalog: [ModelOption], dictationIsBusy: Bool, loadFailure: ModelLoadFailure?) {
        if let pendingID {
            let name = catalog.first { $0.id == pendingID }?.name ?? pendingID
            self = .pending(modelName: name, afterDictation: dictationIsBusy)
        } else if let loadFailure {
            self = .failed(loadFailure)
        } else {
            return nil
        }
    }

    var text: String {
        switch self {
        case .pending(let name, afterDictation: true): "\(name) loads when the dictation ends."
        case .pending(let name, afterDictation: false): "\(name) loads after the current model."
        case .failed(let failure): failure.message
        }
    }

    /// Whether the message reports a problem, drawn in the attention colour.
    var needsAttention: Bool {
        if case .failed = self { return true }
        return false
    }
}
