@testable import Sottovoce

/// An engine that answers with scripted text, loads and unloads instantly unless held at a gate,
/// and follows the busy rules of `TranscriptionEngine`.
actor FakeTranscriptionEngine: TranscriptionEngine, MainExecutorActor {
    struct Request: Equatable {
        let seconds: Double
        let language: String
        let prompt: String?
    }

    nonisolated let loadProgress: AsyncStream<Double>
    private let progressContinuation: AsyncStream<Double>.Continuation
    nonisolated let loadActivity: AsyncStream<ModelLoadActivity>
    private let activityContinuation: AsyncStream<ModelLoadActivity>.Continuation
    private let log: CallLog
    private var gate: Gate?
    private var loadGate: Gate?
    private var unloadGate: Gate?
    private var failingIDs: Set<String> = []
    private var isLoading = false
    private var result: Result<String, Error> = .success("hello world")
    private(set) var isModelLoaded = true
    private(set) var loadedModelID: String?
    private(set) var requests: [Request] = []
    /// Loads, skipped loads and unloads, in the order they were asked for.
    private(set) var modelCalls: [String] = []

    init(log: CallLog) {
        self.log = log
        (loadProgress, progressContinuation) = AsyncStream.makeStream()
        (loadActivity, activityContinuation) = AsyncStream.makeStream()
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

    func holdLoads(at gate: Gate) {
        loadGate = gate
    }

    func holdUnloads(at gate: Gate) {
        unloadGate = gate
    }

    func failLoads(of id: String) {
        failingIDs.insert(id)
    }

    func reportProgress(_ progress: Double) {
        progressContinuation.yield(progress)
    }

    func reportActivity(of id: String, downloading isDownloading: Bool) {
        activityContinuation.yield(ModelLoadActivity(modelID: id, isDownloading: isDownloading))
    }

    func loadModel(id: String) async {
        guard !isLoading && !isModelLoaded else {
            modelCalls.append("skip \(id)")
            return
        }
        modelCalls.append("load \(id)")
        activityContinuation.yield(ModelLoadActivity(modelID: id, isDownloading: false))
        isLoading = true
        if let loadGate {
            await loadGate.pass()
        }
        if !failingIDs.contains(id) {
            isModelLoaded = true
            loadedModelID = id
        }
        isLoading = false
    }

    func unloadModel() async {
        modelCalls.append("unload")
        if let unloadGate {
            await unloadGate.pass()
        }
        isModelLoaded = false
        loadedModelID = nil
    }

    func transcribe(_ request: TranscriptionRequest) async throws -> String {
        await log.record("transcribe")
        guard isModelLoaded else {
            throw TranscriptionError.modelNotLoaded
        }
        requests.append(Request(seconds: request.audio.duration, language: request.language, prompt: request.vocabulary.prompt))
        if let gate {
            await gate.pass()
        }
        return try result.get()
    }
}
