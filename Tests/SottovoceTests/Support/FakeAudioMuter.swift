@testable import Sottovoce

actor FakeAudioMuter: SystemAudioMuting {
    private let log: CallLog
    private var muteError: Error?

    init(log: CallLog) {
        self.log = log
    }

    func failMute(with error: Error) {
        muteError = error
    }

    func muteSystemAudio() async throws {
        await log.record("mute")
        if let muteError {
            throw muteError
        }
    }

    func restoreSystemAudio() async throws {
        await log.record("restore")
    }
}
