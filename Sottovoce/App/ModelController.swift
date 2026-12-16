import Combine
import Foundation

/// Owns the loading of the transcription model: it is the only caller that loads or unloads the engine's
/// model and the only reader of its load progress, which it publishes with the load state.
///
/// Loads run one at a time. A selection replaces the model in memory once the load in flight has ended and
/// while no dictation is busy, so a dictation transcribes with the model that was in memory when it started.
@MainActor
final class ModelController: ObservableObject {
    /// Whether the engine had a model ready when the last load or reload ended.
    @Published private(set) var isModelLoaded = false
    /// The id of the model in memory when the last load or reload ended. It differs from the selected model
    /// after a fallback or while a selection waits.
    @Published private(set) var loadedModelID: String?
    /// The selected model waiting to replace the model in memory once the load in flight and the dictation
    /// in progress have ended, or nil when no selection waits.
    @Published private(set) var pendingModelID: String?
    /// Why the last load ended with no model in memory, or nil when it ended with one.
    @Published private(set) var loadFailure: ModelLoadFailure?
    /// Progress of the running load from 0 to 1, as last reported by the engine.
    @Published private(set) var loadProgress = 0.0
    /// The model of the load in flight, or nil when none runs.
    @Published private(set) var loadingModelID: String?
    /// The model the load in flight is trying now: the one asked for, or the fallback after it failed.
    @Published private(set) var attemptedModelID: String?
    /// Whether the attempt in flight is receiving model files from the network.
    @Published private(set) var isDownloading = false
    /// The models offered for selection, in display order.
    let catalog: [ModelOption]

    private let engine: any TranscriptionEngine
    private let preferences: Preferences
    private let dictation: DictationSession
    private let report: (String) -> Void
    private var isLoading = false
    private var settledWaiters: [CheckedContinuation<Void, Never>] = []
    private var busyObservation: AnyCancellable?

    /// `dictation` tells when a dictation is busy; a selection made meanwhile is applied when it ends.
    /// `report` records launch outcomes on the console and in the diagnostic log.
    init(
        engine: any TranscriptionEngine,
        preferences: Preferences,
        dictation: DictationSession,
        catalog: [ModelOption],
        report: @escaping (String) -> Void
    ) {
        self.engine = engine
        self.preferences = preferences
        self.dictation = dictation
        self.catalog = catalog
        self.report = report
        let progress = engine.loadProgress
        Task { [weak self] in
            for await value in progress {
                self?.loadProgress = value
            }
        }
        let attempts = engine.loadActivity
        Task { [weak self] in
            for await attempt in attempts {
                guard let self else { return }
                follow(attempt)
            }
        }
        busyObservation = dictation.busyChanges.sink { [weak self] isBusy in
            if !isBusy {
                self?.applyPendingSelection()
            }
        }
    }

    /// The selection waiting to load, or nil when none waits or it is the model the load in flight is trying now.
    /// A wait for that model stays in `pendingModelID`, so a failed attempt is tried again. A model chosen again
    /// while its fallback loads is shown waiting, and is tried once more when the fallback ends.
    var queuedModelID: String? {
        pendingModelID == attemptedModelID ? nil : pendingModelID
    }

    /// The load in flight: idle, loading, or downloading with its progress.
    var loadPhase: ModelLoadPhase {
        guard let id = attemptedModelID, let option = catalog.first(where: { $0.id == id }) else { return .idle }
        return isDownloading ? .downloading(option, progress: loadProgress) : .loading(option)
    }

    /// The catalog entry of the model in memory when one is ready, of the selected model otherwise.
    var currentOption: ModelOption? {
        let id = isModelLoaded ? loadedModelID : preferences.selectedModel
        return catalog.first { $0.id == id }
    }

    /// Loads the selected model when the microphone is granted, and loads nothing otherwise. When a selection
    /// is already loading or waiting, launch loads nothing itself and waits for it like `select` does.
    /// Returns once the load has ended.
    func loadAtLaunch(microphoneGranted: Bool) async {
        guard microphoneGranted else {
            report("[ModelController] ⚠️ Skipping model load - microphone permission not granted")
            return
        }
        await loadSelected()
    }

    /// Loads the selected model and returns once the load has ended. A selection made meanwhile is loaded
    /// after it; when one is already loading or waiting, this loads nothing itself and waits for it.
    func loadSelected() async {
        let id = preferences.selectedModel
        report("[ModelController] 🚀 Starting model load: \(id)")
        if isLoading || pendingModelID != nil {
            await untilSettled()
        } else {
            await load(id)
        }
        report("[ModelController] ✅ Model load complete - isModelLoaded: \(isModelLoaded)")
    }

    private func load(_ id: String) async {
        isLoading = true
        beginLoad(of: id)
        await engine.loadModel(id: id)
        await publishLoadState(of: id)
        endLoad()
        isLoading = false
        applyPendingSelection()
    }

    /// Whether no model is in memory, none is loading and no selection waits to load.
    var isIdleWithoutModel: Bool {
        !isModelLoaded && !isLoading && pendingModelID == nil
    }

    /// Saves `id` as the selected model and replaces the model in memory with it, unless `id` is already in
    /// memory. While a load runs or a dictation is busy the replacement waits in `pendingModelID`, and a later
    /// selection takes its place. Returns the wait for the replacement, or nil when there is none.
    /// `onReloaded` runs once no selection waits and no replacement runs, with their load state published.
    @discardableResult
    func select(_ id: String, onReloaded: @escaping () -> Void = {}) -> Task<Void, Never>? {
        preferences.selectedModel = id
        guard !isModelLoaded || loadedModelID != id else {
            pendingModelID = nil
            applyPendingSelection()
            return nil
        }
        pendingModelID = id
        applyPendingSelection()
        return Task {
            await untilSettled()
            onReloaded()
        }
    }

    private func applyPendingSelection() {
        guard !isLoading else { return }
        guard pendingModelID != nil else {
            resumeSettledWaiters()
            return
        }
        isLoading = true
        Task {
            await replaceWhileNoDictationIsBusy()
            isLoading = false
            if pendingModelID == nil {
                resumeSettledWaiters()
            }
        }
    }

    private func replaceWhileNoDictationIsBusy() async {
        while let id = pendingModelID, !dictation.isBusy {
            pendingModelID = nil
            guard !isModelLoaded || loadedModelID != id else { continue }
            beginLoad(of: id)
            isModelLoaded = false
            loadedModelID = nil
            await engine.unloadModel()
            await engine.loadModel(id: id)
            await publishLoadState(of: id)
            endLoad()
        }
    }

    private func beginLoad(of id: String) {
        loadingModelID = id
        attemptedModelID = id
        isDownloading = false
    }

    private func endLoad() {
        loadingModelID = nil
        attemptedModelID = nil
        isDownloading = false
    }

    private func follow(_ attempt: ModelLoadActivity) {
        guard loadingModelID != nil else { return }
        attemptedModelID = attempt.modelID
        isDownloading = attempt.isDownloading
    }

    private func untilSettled() async {
        guard isLoading || pendingModelID != nil else { return }
        await withCheckedContinuation { settledWaiters.append($0) }
    }

    private func resumeSettledWaiters() {
        let waiters = settledWaiters
        settledWaiters.removeAll()
        waiters.forEach { $0.resume() }
    }

    private func publishLoadState(of requestedID: String) async {
        loadedModelID = await engine.loadedModelID
        isModelLoaded = await engine.isModelLoaded
        loadFailure = isModelLoaded ? nil : failure(of: requestedID)
    }

    private func failure(of requestedID: String) -> ModelLoadFailure {
        ModelLoadFailure(
            modelName: name(of: requestedID),
            fallbackName: requestedID == ModelOption.defaultID ? nil : name(of: ModelOption.defaultID)
        )
    }

    private func name(of id: String) -> String {
        catalog.first { $0.id == id }?.name ?? id
    }
}
