import Foundation
import Testing
@testable import Sottovoce

@MainActor
final class ModelControllerTests {
    private let store = IsolatedDefaults()
    private let engine = FakeTranscriptionEngine(log: CallLog())
    private let recorder = EventRecorder()
    private let small = "openai_whisper-small_216MB"
    private let medium = "openai_whisper-medium"
    private lazy var preferences = Preferences(defaults: store.defaults)
    private lazy var controller = ModelController(
        engine: engine,
        preferences: preferences,
        catalog: ModelOption.all,
        report: { [recorder] in recorder.record($0) }
    )

    init() async {
        await engine.setModelLoaded(false)
    }

    // MARK: Launch

    @Test func launchWithoutTheMicrophoneLoadsNothing() async {
        await controller.loadAtLaunch(microphoneGranted: false)

        #expect(await engine.modelCalls.isEmpty)
        #expect(!controller.isModelLoaded)
        #expect(recorder.events == ["[AppDelegate] ⚠️ Skipping model load - microphone permission not granted"])
    }

    @Test func launchLoadsTheSelectedModel() async {
        preferences.selectedModel = small
        await controller.loadAtLaunch(microphoneGranted: true)

        #expect(await engine.modelCalls == ["load \(small)"])
        #expect(controller.isModelLoaded)
        #expect(recorder.events == [
            "[AppDelegate] 🚀 Starting model load: \(small)",
            "[AppDelegate] ✅ Model load complete - isModelLoaded: true",
        ])
    }

    @Test func failedLaunchLoadLeavesTheModelUnloaded() async {
        await engine.failLoads(of: ModelOption.defaultID)
        await controller.loadAtLaunch(microphoneGranted: true)

        #expect(!controller.isModelLoaded)
        #expect(recorder.events.last == "[AppDelegate] ✅ Model load complete - isModelLoaded: false")
    }

    // MARK: Selection

    @Test func selectingTheLoadedModelDoesNothing() async {
        await controller.loadAtLaunch(microphoneGranted: true)

        #expect(controller.select(ModelOption.defaultID) == nil)
        #expect(await engine.modelCalls == ["load \(ModelOption.defaultID)"])
    }

    @Test func selectingTheUnloadedSelectedModelRetriesIt() async {
        await controller.select(ModelOption.defaultID)?.value

        #expect(await engine.modelCalls == ["unload", "load \(ModelOption.defaultID)"])
        #expect(controller.isModelLoaded)
    }

    @Test func selectingAnotherModelSavesItThenUnloadsAndLoads() async {
        await controller.loadAtLaunch(microphoneGranted: true)
        let reload = controller.select(small)

        #expect(preferences.selectedModel == small)
        #expect(store.defaults.string(forKey: "selectedModel") == small)
        await reload?.value
        #expect(await engine.modelCalls == ["load \(ModelOption.defaultID)", "unload", "load \(small)"])
        #expect(await engine.loadedModelID == small)
        #expect(controller.isModelLoaded)
    }

    @Test func modelIsShownUnloadedWhileTheReplacementLoads() async {
        await controller.loadAtLaunch(microphoneGranted: true)
        let gate = Gate()
        await engine.holdLoads(at: gate)
        let reload = controller.select(small)

        #expect(await gate.waitForArrival())
        #expect(!controller.isModelLoaded)
        await gate.open()
        await reload?.value
        #expect(controller.isModelLoaded)
    }

    // MARK: Idle

    @Test func aControllerWithoutAModelIsIdleUntilALoadStarts() async {
        #expect(controller.isIdleWithoutModel)

        let gate = Gate()
        await engine.holdLoads(at: gate)
        let launch = Task { await controller.loadAtLaunch(microphoneGranted: true) }
        #expect(await gate.waitForArrival())
        #expect(!controller.isIdleWithoutModel)

        await gate.open()
        await launch.value
        #expect(!controller.isIdleWithoutModel)
    }

    @Test func aReloadIsNotIdleFromTheMomentItIsRequested() async {
        let gate = Gate()
        await engine.holdLoads(at: gate)

        let reload = controller.select(small)
        #expect(!controller.isIdleWithoutModel)

        #expect(await gate.waitForArrival())
        await gate.open()
        await reload?.value
        #expect(!controller.isIdleWithoutModel)
    }

    @Test func aFailedLoadLeavesTheControllerIdleWithoutAModel() async {
        await engine.failLoads(of: ModelOption.defaultID)
        await controller.loadSelected()

        #expect(controller.isIdleWithoutModel)
    }

    @Test func onReloadedRunsOnceTheLoadStateIsPublished() async {
        var loadedWhenReloaded: Bool?
        let reload = controller.select(small, onReloaded: { [unowned self] in
            loadedWhenReloaded = controller.isModelLoaded
        })
        await reload?.value
        #expect(loadedWhenReloaded == true)
    }

    @Test func failedSelectionLeavesItSavedAndTheModelUnloaded() async {
        await engine.failLoads(of: small)
        await controller.select(small)?.value

        #expect(preferences.selectedModel == small)
        #expect(!controller.isModelLoaded)
    }

    @Test func selectionDuringTheLaunchLoadIsDroppedAndTheLaunchModelWins() async {
        let gate = Gate()
        await engine.holdLoads(at: gate)
        let launch = Task { await controller.loadAtLaunch(microphoneGranted: true) }
        #expect(await gate.waitForArrival())

        await controller.select(small)?.value
        #expect(!controller.isModelLoaded)

        await gate.open()
        await launch.value
        #expect(preferences.selectedModel == small)
        #expect(await engine.loadedModelID == ModelOption.defaultID)
        #expect(controller.isModelLoaded)
        #expect(await engine.modelCalls == ["load \(ModelOption.defaultID)", "unload", "skip \(small)"])
    }

    // MARK: Engines

    /// A controller over an `EngineSwitch` that runs Whisper and Parakeet models on two unloaded fakes.
    private func switchingController() async -> (ModelController, EngineSwitch, whisper: FakeTranscriptionEngine, parakeet: FakeTranscriptionEngine) {
        let whisper = FakeTranscriptionEngine(log: CallLog())
        let parakeet = FakeTranscriptionEngine(log: CallLog())
        await whisper.setModelLoaded(false)
        await parakeet.setModelLoaded(false)
        let engines = EngineSwitch(engines: [.whisper: whisper, .parakeet: parakeet], catalog: ModelOption.all)
        let controller = ModelController(engine: engines, preferences: preferences, catalog: ModelOption.all, report: { _ in })
        return (controller, engines, whisper, parakeet)
    }

    @Test func selectingAModelOfAnotherEngineReplacesTheEngineWithTheSameSequence() async {
        let (controller, engines, whisper, parakeet) = await switchingController()
        await controller.loadAtLaunch(microphoneGranted: true)
        let gate = Gate()
        await parakeet.holdLoads(at: gate)
        var loadedWhenReloaded: Bool?

        let reload = controller.select(ModelOption.parakeetUltraID, onReloaded: { loadedWhenReloaded = controller.isModelLoaded })

        #expect(store.defaults.string(forKey: "selectedModel") == ModelOption.parakeetUltraID)
        #expect(await gate.waitForArrival())
        #expect(!controller.isModelLoaded)
        #expect(await whisper.modelCalls == ["load \(ModelOption.defaultID)", "unload"])
        await gate.open()
        await reload?.value
        #expect(loadedWhenReloaded == true)
        #expect(await parakeet.modelCalls == ["load \(ModelOption.parakeetUltraID)"])
        #expect(await engines.loadedModelID == ModelOption.parakeetUltraID)
    }

    @Test func failedParakeetSelectionStaysSavedAndRunsOnTheDefaultModel() async {
        let (controller, engines, _, parakeet) = await switchingController()
        await parakeet.failLoads(of: ModelOption.parakeetUltraID)

        await controller.select(ModelOption.parakeetUltraID)?.value

        #expect(preferences.selectedModel == ModelOption.parakeetUltraID)
        #expect(controller.isModelLoaded)
        #expect(await engines.loadedModelID == ModelOption.defaultID)
    }

    @Test func loadedModelIsPublishedAfterLaunchAndReloadAndClearedWhileReloading() async {
        await controller.loadAtLaunch(microphoneGranted: true)
        #expect(controller.loadedModelID == ModelOption.defaultID)

        let gate = Gate()
        await engine.holdLoads(at: gate)
        let reload = controller.select(small)
        #expect(await gate.waitForArrival())
        #expect(controller.loadedModelID == nil)
        await gate.open()
        await reload?.value
        #expect(controller.loadedModelID == small)
    }

    @Test func failedParakeetSelectionLeavesTheLanguageChoiceToTheWhisperFallback() async throws {
        let (controller, engines, whisper, parakeet) = await switchingController()
        preferences.language = "ja"
        await parakeet.failLoads(of: ModelOption.parakeetUltraID)

        await controller.select(ModelOption.parakeetUltraID)?.value

        #expect(preferences.selectedModel == ModelOption.parakeetUltraID)
        #expect(controller.loadedModelID == ModelOption.defaultID)
        #expect(controller.currentOption?.id == ModelOption.defaultID)
        #expect(controller.currentOption?.acceptsLanguageChoice == true)
        _ = try await engines.transcribe(TranscriptionRequest(
            audio: AudioData(samples: Array(repeating: 0, count: 16_000)),
            language: preferences.language,
            vocabulary: preferences.vocabulary
        ))
        #expect(await whisper.requests.map(\.language) == ["ja"])
    }

    @Test func selectingParakeetAgainAfterItsFallbackRetriesIt() async {
        let (controller, engines, _, parakeet) = await switchingController()
        await parakeet.failLoads(of: ModelOption.parakeetUltraID)
        await controller.select(ModelOption.parakeetUltraID)?.value

        let retry = controller.select(ModelOption.parakeetUltraID)

        #expect(retry != nil)
        await retry?.value
        #expect(await parakeet.modelCalls == ["load \(ModelOption.parakeetUltraID)", "load \(ModelOption.parakeetUltraID)"])
        #expect(await engines.loadedModelID == ModelOption.defaultID)
    }

    @Test func selectionOfAnotherEngineDuringTheLaunchLoadLeavesTheLaunchModelCurrent() async {
        let (controller, engines, whisper, parakeet) = await switchingController()
        let gate = Gate()
        await whisper.holdLoads(at: gate)
        let launch = Task { await controller.loadAtLaunch(microphoneGranted: true) }
        #expect(await gate.waitForArrival())

        await controller.select(ModelOption.parakeetUltraID)?.value
        #expect(controller.currentOption?.engine == .parakeet)

        await gate.open()
        await launch.value
        #expect(preferences.selectedModel == ModelOption.parakeetUltraID)
        #expect(await parakeet.modelCalls.isEmpty)
        #expect(controller.loadedModelID == ModelOption.defaultID)
        #expect(controller.currentOption?.engine == .whisper)
        #expect(controller.currentOption?.acceptsLanguageChoice == true)
        #expect(await engines.loadedModelID == ModelOption.defaultID)
    }

    // MARK: Progress

    @Test func publishesTheEngineProgress() async {
        #expect(controller.loadProgress == 0)
        for value in [0, 0.1, 1] {
            await engine.reportProgress(value)
            let deadline = Date().addingTimeInterval(2)
            while controller.loadProgress != value && Date() < deadline {
                await Task.yield()
            }
            #expect(controller.loadProgress == value)
        }
    }

    @Test func currentOptionIsTheSelectedModelWhileNothingIsLoaded() {
        #expect(controller.currentOption?.id == ModelOption.defaultID)
        preferences.selectedModel = ModelOption.parakeetUltraID
        #expect(controller.currentOption?.engine == .parakeet)
    }

    @Test func offersTheCatalogItWasGiven() {
        #expect(controller.catalog.map(\.id) == ModelOption.all.map(\.id))
    }
}
