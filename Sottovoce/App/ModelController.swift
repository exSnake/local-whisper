import Combine
import Foundation

/// Owns the loading of the transcription model: it is the only caller that loads or unloads the engine's
/// model and the only reader of its load progress, which it publishes with the load state.
@MainActor
final class ModelController: ObservableObject {
    /// Whether the engine had a model ready when the last load or reload ended.
    @Published private(set) var isModelLoaded = false
    /// The id of the model in memory when the last load or reload ended. It differs from the selected model
    /// after a fallback or when a selection arrived while another load ran.
    @Published private(set) var loadedModelID: String?
    /// Progress of the running load from 0 to 1, as last reported by the engine.
    @Published private(set) var loadProgress = 0.0
    /// The models offered for selection, in display order.
    let catalog: [ModelOption]

    private let engine: any TranscriptionEngine
    private let preferences: Preferences
    private let report: (String) -> Void
    private var runningLoads = 0

    /// `report` records launch outcomes on the console and in the diagnostic log.
    init(
        engine: any TranscriptionEngine,
        preferences: Preferences,
        catalog: [ModelOption],
        report: @escaping (String) -> Void
    ) {
        self.engine = engine
        self.preferences = preferences
        self.catalog = catalog
        self.report = report
        let progress = engine.loadProgress
        Task { [weak self] in
            for await value in progress {
                self?.loadProgress = value
            }
        }
    }

    /// The catalog entry of the model in memory when one is ready, of the selected model otherwise.
    var currentOption: ModelOption? {
        let id = isModelLoaded ? loadedModelID : preferences.selectedModel
        return catalog.first { $0.id == id }
    }

    /// Loads the selected model when the microphone is granted, and loads nothing otherwise.
    /// Returns once the load has ended.
    func loadAtLaunch(microphoneGranted: Bool) async {
        guard microphoneGranted else {
            report("[AppDelegate] ⚠️ Skipping model load - microphone permission not granted")
            return
        }
        await loadSelected()
    }

    /// Loads the selected model and returns once the load has ended.
    func loadSelected() async {
        report("[AppDelegate] 🚀 Starting model load: \(preferences.selectedModel)")
        runningLoads += 1
        await engine.loadModel(id: preferences.selectedModel)
        await publishLoadState()
        runningLoads -= 1
        report("[AppDelegate] ✅ Model load complete - isModelLoaded: \(isModelLoaded)")
    }

    /// Whether no model is in memory and none is loading.
    var isIdleWithoutModel: Bool {
        !isModelLoaded && runningLoads == 0
    }

    /// Saves `id` as the selected model and replaces the model in memory with it, unless `id` is already
    /// selected and in memory. Returns the reload, or nil when there is none. `onReloaded` runs once the
    /// load state of the reload is published.
    @discardableResult
    func select(_ id: String, onReloaded: @escaping () -> Void = {}) -> Task<Void, Never>? {
        guard id != preferences.selectedModel || !isModelLoaded || loadedModelID != id else { return nil }
        preferences.selectedModel = id
        runningLoads += 1
        return Task {
            await engine.unloadModel()
            isModelLoaded = false
            loadedModelID = nil
            await engine.loadModel(id: id)
            await publishLoadState()
            runningLoads -= 1
            onReloaded()
        }
    }

    private func publishLoadState() async {
        loadedModelID = await engine.loadedModelID
        isModelLoaded = await engine.isModelLoaded
    }
}
