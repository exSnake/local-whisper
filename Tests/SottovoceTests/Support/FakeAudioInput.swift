import Synchronization
@testable import Sottovoce

/// Stands in for the microphone: a test hands chunks to the capture service with `send(_:)`,
/// as the tap would from the audio thread, and with `sendAfterStop(_:)` as a tap still running
/// when the previous recording stopped.
final class FakeAudioInput: AudioInput, Sendable {
    private let deliver = Mutex<(@Sendable ([Float]) -> Void)?>(nil)
    private let stoppedDeliver = Mutex<(@Sendable ([Float]) -> Void)?>(nil)

    func start(deliver: @escaping @Sendable ([Float]) -> Void) throws {
        self.deliver.withLock { $0 = deliver }
    }

    func stop() {
        let stopped = deliver.withLock { current in
            defer { current = nil }
            return current
        }
        stoppedDeliver.withLock { $0 = stopped }
    }

    /// Delivers `samples` when the input is started, and drops them otherwise.
    func send(_ samples: [Float]) {
        deliver.withLock { $0 }?(samples)
    }

    /// Delivers `samples` through the most recently stopped recording's handler.
    func sendAfterStop(_ samples: [Float]) {
        stoppedDeliver.withLock { $0 }?(samples)
    }
}
