/// What the Last transcription card says after its copy button is pressed.
enum CopyFeedback: Equatable {
    case copied
    /// The board refused the text or another writer took it during the copy.
    case failed

    /// Writes `text` through `clipboard` and tells how it went.
    init(writing text: String, to clipboard: ClipboardWriter) {
        do {
            try clipboard.write(text)
            self = .copied
        } catch {
            self = .failed
        }
    }

    var text: String {
        switch self {
        case .copied: "Copied"
        case .failed: "Could not copy"
        }
    }

    /// Whether the message reports a problem, drawn in the warning colour.
    var needsAttention: Bool {
        self == .failed
    }
}
