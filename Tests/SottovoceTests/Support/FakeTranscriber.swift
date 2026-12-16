@testable import Sottovoce

actor FakeTranscriber: Transcribing, MainExecutorActor {
    struct Request: Equatable {
        let seconds: Double
        let language: String
        let prompt: String?
    }

    private let log: CallLog
    private var gate: Gate?
    private var result: Result<String, Error> = .success("hello world")
    private(set) var isModelLoaded = true
    private(set) var requests: [Request] = []

    init(log: CallLog) {
        self.log = log
    }

    func setModelLoaded(_ loaded: Bool) {
        isModelLoaded = loaded
    }

    func respond(with text: String) {
        result = .success(text)
    }

    func fail(with error: Error) {
        result = .failure(error)
    }

    func hold(at gate: Gate) {
        self.gate = gate
    }

    func transcribe(_ audio: AudioData, language: String, prompt: String?) async throws -> String {
        await log.record("transcribe")
        requests.append(Request(seconds: audio.duration, language: language, prompt: prompt))
        if let gate {
            await gate.pass()
        }
        return try result.get()
    }
}
