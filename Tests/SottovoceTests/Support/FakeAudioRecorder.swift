@testable import Sottovoce

actor FakeAudioRecorder: AudioRecording {
    private let log: CallLog
    private var startGate: Gate?
    private var startError: Error?
    private var recordedSeconds = 2.0

    init(log: CallLog) {
        self.log = log
    }

    func holdStart(at gate: Gate) {
        startGate = gate
    }

    func failStart(with error: Error) {
        startError = error
    }

    func record(seconds: Double) {
        recordedSeconds = seconds
    }

    func startRecording() async throws {
        await log.record("start")
        if let startGate {
            await startGate.pass()
        }
        if let startError {
            throw startError
        }
    }

    func stopRecording() async -> AudioData {
        await log.record("stop")
        return AudioData(samples: Array(repeating: 0, count: Int(recordedSeconds * 16_000)))
    }
}
