import Foundation

/// Serves each model of a catalog with the engine it runs on, so callers load, unload and transcribe through a
/// single engine whatever model is selected.
///
/// The engine of the last load is the active one: unloading and transcribing go to it. When a model fails to
/// load and runs on another engine than the fallback model, the fallback model is loaded in its place. An id
/// missing from the catalog counts as a failed load.
actor EngineSwitch: TranscriptionEngine {
    private let engines: [ModelEngine: any TranscriptionEngine]
    private let catalog: [ModelOption]
    private let fallbackModelID: String
    private var activeEngine: (any TranscriptionEngine)?
    private var isLoading = false
    private(set) var isModelLoaded = false
    private(set) var loadedModelID: String?

    nonisolated let loadProgress: AsyncStream<Double>
    nonisolated let loadActivity: AsyncStream<ModelLoadActivity>

    /// `engines` runs the models of `catalog` by their engine. `fallbackModelID` is loaded when a model of
    /// another engine fails to load.
    init(
        engines: [ModelEngine: any TranscriptionEngine],
        catalog: [ModelOption],
        fallbackModelID: String = ModelOption.defaultID
    ) {
        self.engines = engines
        self.catalog = catalog
        self.fallbackModelID = fallbackModelID
        let (stream, continuation) = AsyncStream<Double>.makeStream()
        loadProgress = stream
        let (activity, activityContinuation) = AsyncStream<ModelLoadActivity>.makeStream()
        loadActivity = activity
        for engine in engines.values {
            let progress = engine.loadProgress
            Task {
                for await value in progress {
                    continuation.yield(value)
                }
            }
            let attempts = engine.loadActivity
            Task {
                for await attempt in attempts {
                    activityContinuation.yield(attempt)
                }
            }
        }
    }

    func loadModel(id: String) async {
        guard !isLoading, !isModelLoaded else { return }
        isLoading = true
        defer { isLoading = false }
        await load(id)
        if !isModelLoaded, engineKind(of: id) != engineKind(of: fallbackModelID) {
            await load(fallbackModelID)
        }
    }

    func unloadModel() async {
        isModelLoaded = false
        loadedModelID = nil
        await activeEngine?.unloadModel()
    }

    func transcribe(_ request: TranscriptionRequest) async throws -> String {
        guard isModelLoaded, let activeEngine else {
            throw TranscriptionError.modelNotLoaded
        }
        return try await activeEngine.transcribe(request)
    }

    private func load(_ id: String) async {
        guard let engine = engineKind(of: id).flatMap({ engines[$0] }) else { return }
        activeEngine = engine
        await engine.loadModel(id: id)
        isModelLoaded = await engine.isModelLoaded
        loadedModelID = await engine.loadedModelID
    }

    private func engineKind(of id: String) -> ModelEngine? {
        catalog.first { $0.id == id }?.engine
    }
}
