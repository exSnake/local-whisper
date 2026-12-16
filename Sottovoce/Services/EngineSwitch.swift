import Foundation

/// Serves each model of a catalog with the engine it runs on, so callers load, unload and transcribe through a
/// single engine whatever model is selected.
///
/// The engine of the last load is the active one: unloading and transcribing go to it. When a model fails to
/// load, its fallback from `ModelOption.fallbackID(for:)` is loaded in its place, once: a failed fallback ends
/// the load with no model. An id missing from the catalog counts as a failed load.
actor EngineSwitch: TranscriptionEngine {
    private let engines: [ModelEngine: any TranscriptionEngine]
    private let catalog: [ModelOption]
    private var activeEngine: (any TranscriptionEngine)?
    private var isLoading = false
    private(set) var isModelLoaded = false
    private(set) var loadedModelID: String?

    nonisolated let loadProgress: AsyncStream<Double>
    nonisolated let loadActivity: AsyncStream<ModelLoadActivity>

    /// `engines` runs the models of `catalog` by their engine.
    init(engines: [ModelEngine: any TranscriptionEngine], catalog: [ModelOption]) {
        self.engines = engines
        self.catalog = catalog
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
        if !isModelLoaded {
            await load(ModelOption.fallbackID(for: id))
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
