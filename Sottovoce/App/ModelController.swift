import Combine
import Foundation

/// Owns the loading of the transcription model: it is the only caller that loads or unloads the engine's
/// model and the only reader of its load progress, which it publishes with the load state.
@MainActor
final class ModelController: ObservableObject {
    /// Whether the engine had a model ready when the last load or reload ended.
    @Published private(set) var isModelLoaded = false
    /// Progress of the running load from 0 to 1, as last reported by the engine.
    @Published private(set) var loadProgress = 0.0
    /// The models offered for selection, in display order.
    let catalog: [ModelOption]

    private let engine: any TranscriptionEngine
    private let preferences: Preferences
    private let report: (String) -> Void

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

    /// The catalog entry of the selected model.
    var selectedOption: ModelOption? {
        catalog.first { $0.id == preferences.selectedModel }
    }

    /// Loads the selected model when the microphone is granted, and loads nothing otherwise.
    /// Returns once the load has ended.
    func loadAtLaunch(microphoneGranted: Bool) async {
        guard microphoneGranted else {
            report("[AppDelegate] ⚠️ Skipping model load - microphone permission not granted")
            return
        }
        report("[AppDelegate] 🚀 Starting model load: \(preferences.selectedModel)")
        await engine.loadModel(id: preferences.selectedModel)
        isModelLoaded = await engine.isModelLoaded
        report("[AppDelegate] ✅ Model load complete - isModelLoaded: \(isModelLoaded)")
    }

    /// Saves `id` as the selected model and replaces the model in memory with it, unless `id` is already
    /// selected and loaded. Returns the reload, or nil when there is none. `onReloaded` runs once the
    /// load state of the reload is published.
    @discardableResult
    func select(_ id: String, onReloaded: @escaping () -> Void = {}) -> Task<Void, Never>? {
        guard id != preferences.selectedModel || !isModelLoaded else { return nil }
        preferences.selectedModel = id
        return Task {
            await engine.unloadModel()
            isModelLoaded = false
            await engine.loadModel(id: id)
            isModelLoaded = await engine.isModelLoaded
            onReloaded()
        }
    }
}
