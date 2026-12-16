import Synchronization
@testable import Sottovoce

/// Stands in for the microphone: a test hands chunks to the capture service with `send(_:)`,
/// as the tap would from the audio thread.
final class FakeAudioInput: AudioInput, Sendable {
    private let deliver = Mutex<(@Sendable ([Float]) -> Void)?>(nil)

    func start(deliver: @escaping @Sendable ([Float]) -> Void) throws {
        self.deliver.withLock { $0 = deliver }
    }

    func stop() {
        deliver.withLock { $0 = nil }
    }

    /// Delivers `samples` when the input is started, and drops them otherwise.
    func send(_ samples: [Float]) {
        deliver.withLock { $0 }?(samples)
    }
}
