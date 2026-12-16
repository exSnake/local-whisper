@testable import Sottovoce

actor FakeAudioMuter: SystemAudioMuting, MainExecutorActor {
    private let log: CallLog
    private var muteError: Error?
    private var onMute: (@MainActor @Sendable () -> Void)?

    init(log: CallLog) {
        self.log = log
    }

    func failMute(with error: Error) {
        muteError = error
    }

    /// Runs `action` on the main actor when the mute call arrives.
    func whenMuting(_ action: @escaping @MainActor @Sendable () -> Void) {
        onMute = action
    }

    func muteSystemAudio() async throws {
        if let onMute {
            await onMute()
        }
        await log.record("mute")
        if let muteError {
            throw muteError
        }
    }

    func restoreSystemAudio() async throws {
        await log.record("restore")
    }
}
