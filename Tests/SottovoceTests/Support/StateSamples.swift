@testable import Sottovoce

/// Transcription states sampled by a fake while the coordinator calls it.
@MainActor
final class StateSamples {
    private(set) var values: [TranscriptionState] = []

    func append(_ state: TranscriptionState) {
        values.append(state)
    }
}
