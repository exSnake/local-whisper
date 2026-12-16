@testable import Sottovoce

/// Logs `start` and `stop` when the call returns, so an entry means the coordinator has the result.
actor FakeAudioRecorder: AudioRecording, MainExecutorActor {
    private let log: CallLog
    private var startGate: Gate?
    private var stopGate: Gate?
    private var startError: Error?
    private var recordedSeconds = 2.0

    init(log: CallLog) {
        self.log = log
    }

    func holdStart(at gate: Gate) {
        startGate = gate
    }

    func holdStop(at gate: Gate) {
        stopGate = gate
    }

    func failStart(with error: Error) {
        startError = error
    }

    func record(seconds: Double) {
        recordedSeconds = seconds
    }

    func startRecording() async throws {
        if let startGate {
            await startGate.pass()
        }
        await log.record("start")
        if let startError {
            throw startError
        }
    }

    func stopRecording() async -> AudioData {
        if let stopGate {
            await stopGate.pass()
        }
        await log.record("stop")
        return AudioData(samples: Array(repeating: 0, count: Int(recordedSeconds * 16_000)))
    }
}
