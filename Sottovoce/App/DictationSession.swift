import Combine

/// The published outcome of dictation, followed by the menu, the menu bar glyph, the indicator
/// and the hotkey gesture. `TranscriptionCoordinator` is its only writer: within one change it
/// publishes `state` before clearing `errorMessage`, and sets `errorMessage` before an error `state`.
@MainActor
final class DictationSession: ObservableObject {
    @Published var state: TranscriptionState = .idle
    /// Detail of the last refusal or failure. It survives the error state falling back to idle.
    @Published var errorMessage: String?
    /// Why the last transcription was kept back from the focused application, until the next recording starts.
    @Published var deliveryFailure: DeliveryFailure?
    /// Text of the last finished transcription, empty when it produced none.
    @Published var lastTranscription = ""
}
