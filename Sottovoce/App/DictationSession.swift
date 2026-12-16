import Combine

/// The published outcome of dictation, followed by the menu, the menu bar glyph, the indicator,
/// the hotkey gesture and the model controller. `TranscriptionCoordinator` is its only writer: within
/// one change it publishes `state` before clearing `errorMessage`, and sets `errorMessage` before an error `state`.
@MainActor
final class DictationSession: ObservableObject {
    @Published var state: TranscriptionState = .idle
    /// Whether a start is running its checks, before `state` reports the recording or the refusal.
    @Published var isStarting = false
    /// Detail of the last refusal or failure. It survives the error state falling back to idle.
    @Published var errorMessage: String?
    /// Why the last transcription was kept back from the focused application, until the next recording starts.
    @Published var deliveryFailure: DeliveryFailure?
    /// Text of the last finished transcription, empty when it produced none.
    @Published var lastTranscription = ""

    /// Whether a dictation relies on the model in memory: from the checks of its start until it returns
    /// to idle or ends in an error.
    var isBusy: Bool {
        Self.isBusy(isStarting: isStarting, state: state)
    }

    /// `isBusy` at subscription and at each change. A value arrives before the session holds it, so a
    /// subscriber reads `isBusy` again only after a suspension.
    var busyChanges: AnyPublisher<Bool, Never> {
        $isStarting.combineLatest($state)
            .map { Self.isBusy(isStarting: $0, state: $1) }
            .removeDuplicates()
            .eraseToAnyPublisher()
    }

    private static func isBusy(isStarting: Bool, state: TranscriptionState) -> Bool {
        isStarting || state == .recording || state == .transcribing
    }
}
