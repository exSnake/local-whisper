import Foundation
import Testing
@testable import Sottovoce

@MainActor
final class ModelControllerTests {
    private let store = IsolatedDefaults()
    private let engine = FakeTranscriptionEngine(log: CallLog())
    private let recorder = EventRecorder()
    private let session = DictationSession()
    private let small = "openai_whisper-small_216MB"
    private let medium = "openai_whisper-medium"
    private lazy var preferences = Preferences(defaults: store.defaults)
    private lazy var controller = ModelController(
        engine: engine,
        preferences: preferences,
        dictation: session,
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
        #expect(recorder.events == ["[ModelController] ⚠️ Skipping model load - microphone permission not granted"])
    }

    @Test func launchLoadsTheSelectedModel() async {
        preferences.selectedModel = small
        await controller.loadAtLaunch(microphoneGranted: true)

        #expect(await engine.modelCalls == ["load \(small)"])
        #expect(controller.isModelLoaded)
        #expect(recorder.events == [
            "[ModelController] 🚀 Starting model load: \(small)",
            "[ModelController] ✅ Model load complete - isModelLoaded: true",
        ])
    }

    @Test func failedLaunchLoadLeavesTheModelUnloaded() async {
        await engine.failLoads(of: ModelOption.defaultID)
        await controller.loadAtLaunch(microphoneGranted: true)

        #expect(!controller.isModelLoaded)
        #expect(recorder.events.last == "[ModelController] ✅ Model load complete - isModelLoaded: false")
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

    @Test func selectionDuringTheLaunchLoadLoadsOnceTheLaunchLoadEnds() async {
        let gate = Gate()
        await engine.holdLoads(at: gate)
        let launch = Task { await controller.loadAtLaunch(microphoneGranted: true) }
        #expect(await gate.waitForArrival())

        let reload = controller.select(small)
        #expect(preferences.selectedModel == small)
        #expect(controller.pendingModelID == small)
        #expect(!controller.isModelLoaded)

        await gate.open()
        await launch.value
        await reload?.value
        #expect(await engine.modelCalls == ["load \(ModelOption.defaultID)", "unload", "load \(small)"])
        #expect(controller.loadedModelID == small)
        #expect(controller.pendingModelID == nil)
        #expect(controller.isModelLoaded)
    }

    @Test func onlyTheLastSelectionDuringTheLaunchLoadIsLoaded() async {
        let gate = Gate()
        await engine.holdLoads(at: gate)
        let launch = Task { await controller.loadAtLaunch(microphoneGranted: true) }
        #expect(await gate.waitForArrival())

        let first = controller.select(small)
        let second = controller.select(medium)

        await gate.open()
        await launch.value
        await first?.value
        await second?.value
        #expect(await engine.modelCalls == ["load \(ModelOption.defaultID)", "unload", "load \(medium)"])
        #expect(controller.loadedModelID == medium)
    }

    @Test func selectionDuringAReplacementLoadsOnceTheReplacementEnds() async {
        await controller.loadAtLaunch(microphoneGranted: true)
        let gate = Gate()
        await engine.holdLoads(at: gate)
        let first = controller.select(small)
        #expect(await gate.waitForArrival())

        let second = controller.select(medium)
        await gate.open()
        await first?.value
        await second?.value

        #expect(await engine.modelCalls == [
            "load \(ModelOption.defaultID)", "unload", "load \(small)", "unload", "load \(medium)",
        ])
        #expect(controller.loadedModelID == medium)
    }

    // MARK: Failure

    @Test func failedLaunchLoadPublishesTheFailure() async {
        await engine.failLoads(of: ModelOption.defaultID)
        await controller.loadAtLaunch(microphoneGranted: true)

        #expect(controller.loadFailure == ModelLoadFailure(modelName: "Whisper Large v3 Turbo", fallbackName: nil))
        #expect(controller.loadFailure?.message == "Could not load Whisper Large v3 Turbo.")
    }

    @Test func failureOfTheModelAndItsFallbackIsPublishedUntilTheNextSuccessfulLoad() async {
        let (controller, _, whisper, parakeet) = await switchingController()
        await parakeet.failLoads(of: ModelOption.parakeetUltraID)
        await whisper.failLoads(of: ModelOption.defaultID)

        await controller.select(ModelOption.parakeetUltraID)?.value

        #expect(!controller.isModelLoaded)
        #expect(controller.loadFailure?.message == "Could not load Parakeet Ultra or Whisper Large v3 Turbo.")
        await controller.select(small)?.value
        #expect(controller.isModelLoaded)
        #expect(controller.loadFailure == nil)
    }

    // MARK: Dictation

    /// Whether the engine is asked to unload within a short bounded wait, with the unload held at `gate`.
    private func unloadArrives(at gate: Gate) async -> Bool {
        await gate.waitForArrival(timeout: 0.2)
    }

    @Test func selectionDuringADictationIsSavedAndLoadedWhenTheDictationEnds() async {
        await controller.loadAtLaunch(microphoneGranted: true)
        let gate = Gate()
        await engine.holdUnloads(at: gate)
        session.state = .recording

        let reload = controller.select(small)

        #expect(preferences.selectedModel == small)
        #expect(controller.pendingModelID == small)
        #expect(await !unloadArrives(at: gate))
        session.state = .transcribing
        #expect(await !unloadArrives(at: gate))
        #expect(controller.loadedModelID == ModelOption.defaultID)
        session.state = .idle
        #expect(await gate.waitForArrival())
        await gate.open()
        await reload?.value
        #expect(await engine.modelCalls == ["load \(ModelOption.defaultID)", "unload", "load \(small)"])
        #expect(controller.loadedModelID == small)
        #expect(controller.pendingModelID == nil)
    }

    @Test func selectionWhileADictationStartsWaitsForTheStartToEnd() async {
        await controller.loadAtLaunch(microphoneGranted: true)
        let gate = Gate()
        await engine.holdUnloads(at: gate)
        session.isStarting = true

        let reload = controller.select(small)

        #expect(await !unloadArrives(at: gate))
        session.state = .error("Permissions needed")
        session.isStarting = false
        #expect(await gate.waitForArrival())
        await gate.open()
        await reload?.value
        #expect(await engine.modelCalls == ["load \(ModelOption.defaultID)", "unload", "load \(small)"])
    }

    @Test func onlyTheLastSelectionDuringADictationIsLoaded() async {
        await controller.loadAtLaunch(microphoneGranted: true)
        session.state = .recording

        let first = controller.select(small)
        let second = controller.select(medium)

        #expect(controller.pendingModelID == medium)
        session.state = .idle
        await first?.value
        await second?.value
        #expect(await engine.modelCalls == ["load \(ModelOption.defaultID)", "unload", "load \(medium)"])
    }

    @Test func selectingTheLoadedModelAgainDuringADictationCancelsTheWaitingSelection() async {
        await controller.loadAtLaunch(microphoneGranted: true)
        let gate = Gate()
        await engine.holdUnloads(at: gate)
        session.state = .recording
        let first = controller.select(small)

        #expect(controller.select(ModelOption.defaultID) == nil)
        await first?.value
        #expect(controller.pendingModelID == nil)
        #expect(preferences.selectedModel == ModelOption.defaultID)
        session.state = .idle
        #expect(await !unloadArrives(at: gate))
        #expect(await engine.modelCalls == ["load \(ModelOption.defaultID)"])
    }

    // MARK: Engines

    /// A controller over an `EngineSwitch` that runs Whisper and Parakeet models on two unloaded fakes.
    private func switchingController() async -> (ModelController, EngineSwitch, whisper: FakeTranscriptionEngine, parakeet: FakeTranscriptionEngine) {
        let whisper = FakeTranscriptionEngine(log: CallLog())
        let parakeet = FakeTranscriptionEngine(log: CallLog())
        await whisper.setModelLoaded(false)
        await parakeet.setModelLoaded(false)
        let engines = EngineSwitch(engines: [.whisper: whisper, .parakeet: parakeet], catalog: ModelOption.all)
        let controller = ModelController(
            engine: engines,
            preferences: preferences,
            dictation: session,
            catalog: ModelOption.all,
            report: { [recorder] in recorder.record($0) }
        )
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
        #expect(controller.loadFailure == nil)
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

    @Test func selectionOfAnotherEngineDuringTheLaunchLoadLoadsOnceTheLaunchLoadEnds() async {
        let (controller, engines, whisper, parakeet) = await switchingController()
        let gate = Gate()
        await whisper.holdLoads(at: gate)
        let launch = Task { await controller.loadAtLaunch(microphoneGranted: true) }
        #expect(await gate.waitForArrival())

        let reload = controller.select(ModelOption.parakeetUltraID)
        #expect(controller.currentOption?.engine == .parakeet)

        await gate.open()
        await launch.value
        await reload?.value
        #expect(preferences.selectedModel == ModelOption.parakeetUltraID)
        #expect(await whisper.modelCalls == ["load \(ModelOption.defaultID)", "unload"])
        #expect(await parakeet.modelCalls == ["load \(ModelOption.parakeetUltraID)"])
        #expect(controller.loadedModelID == ModelOption.parakeetUltraID)
        #expect(controller.currentOption?.acceptsLanguageChoice == false)
        #expect(await engines.loadedModelID == ModelOption.parakeetUltraID)
    }

    @Test func launchDuringASelectionLoadJoinsItAndALaterSelectionIsLoaded() async {
        let (controller, engines, whisper, _) = await switchingController()
        let gate = Gate()
        await whisper.holdLoads(at: gate)
        let first = controller.select(small)
        #expect(await gate.waitForArrival())

        let launch = Task { await controller.loadAtLaunch(microphoneGranted: true) }
        #expect(await eventually { recorder.events.contains { $0.hasPrefix("[ModelController] 🚀") } })
        let second = controller.select(ModelOption.defaultID)
        #expect(controller.pendingModelID == ModelOption.defaultID)

        await gate.open()
        await launch.value
        await first?.value
        await second?.value
        #expect(await whisper.modelCalls == ["load \(small)", "unload", "load \(ModelOption.defaultID)"])
        #expect(await engines.loadedModelID == ModelOption.defaultID)
        #expect(controller.loadedModelID == ModelOption.defaultID)
        #expect(controller.isModelLoaded)
        #expect(preferences.selectedModel == ModelOption.defaultID)
        #expect(controller.pendingModelID == nil)
        #expect(controller.loadFailure == nil)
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

    // MARK: Load phase

    private func phase(becomes expected: ModelLoadPhase) async -> Bool {
        let deadline = Date().addingTimeInterval(2)
        while controller.loadPhase != expected && Date() < deadline {
            await Task.yield()
        }
        return controller.loadPhase == expected
    }

    @Test func aLoadIsLoadingUntilFilesArriveAndDownloadingWhileTheyDo() async {
        let turbo = ModelOption.all[0]
        #expect(controller.loadPhase == .idle)
        let gate = Gate()
        await engine.holdLoads(at: gate)
        let launch = Task { await controller.loadAtLaunch(microphoneGranted: true) }
        #expect(await gate.waitForArrival())
        #expect(controller.loadPhase == .loading(turbo))

        await engine.reportProgress(0.3)
        await engine.reportActivity(of: turbo.id, downloading: true)
        #expect(await phase(becomes: .downloading(turbo, progress: 0.3)))

        await gate.open()
        await launch.value
        #expect(controller.loadPhase == .idle)
    }

    @Test func aFallbackShowsTheModelActuallyLoadingAndKeepsTheSelection() async {
        preferences.selectedModel = small
        let gate = Gate()
        await engine.holdLoads(at: gate)
        let launch = Task { await controller.loadAtLaunch(microphoneGranted: true) }
        #expect(await gate.waitForArrival())

        await engine.reportActivity(of: ModelOption.defaultID, downloading: true)
        await engine.reportProgress(0.5)
        #expect(await phase(becomes: .downloading(ModelOption.all[0], progress: 0.5)))
        #expect(preferences.selectedModel == small)

        await gate.open()
        await launch.value
        #expect(controller.loadPhase == .idle)
    }

    @Test func aLoadFromDiskStaysIndeterminateWhateverItsProgress() async {
        let gate = Gate()
        await engine.holdLoads(at: gate)
        let launch = Task { await controller.loadAtLaunch(microphoneGranted: true) }
        #expect(await gate.waitForArrival())

        await engine.reportActivity(of: ModelOption.defaultID, downloading: false)
        await engine.reportProgress(0.8)
        let deadline = Date().addingTimeInterval(2)
        while controller.loadProgress != 0.8 && Date() < deadline {
            await Task.yield()
        }
        #expect(controller.loadProgress == 0.8)
        #expect(controller.loadPhase == .loading(ModelOption.all[0]))

        await gate.open()
        await launch.value
    }

    @Test func aFailedLoadEndsTheLoadPhase() async {
        await engine.failLoads(of: ModelOption.defaultID)
        await controller.loadAtLaunch(microphoneGranted: true)

        #expect(controller.loadPhase == .idle)
        #expect(controller.loadFailure != nil)
    }

    @Test func theLoadPhaseNamesTheModelBeingLoadedWhileASelectionWaits() async {
        let gate = Gate()
        await engine.holdLoads(at: gate)
        let launch = Task { await controller.loadAtLaunch(microphoneGranted: true) }
        #expect(await gate.waitForArrival())

        controller.select(ModelOption.parakeetUltraID)

        #expect(controller.pendingModelID == ModelOption.parakeetUltraID)
        #expect(controller.loadPhase == .loading(ModelOption.all[0]))
        await gate.open()
        await launch.value
    }

    @Test func returningToTheModelBeingLoadedShowsNoWaitAndLoadsItOnce() async {
        let gate = Gate()
        await engine.holdLoads(at: gate)
        let launch = Task { await controller.loadAtLaunch(microphoneGranted: true) }
        #expect(await gate.waitForArrival())

        controller.select(small)
        controller.select(ModelOption.defaultID)

        #expect(controller.queuedModelID == nil)
        #expect(controller.loadPhase == .loading(ModelOption.all[0]))
        await gate.open()
        await launch.value
        #expect(await engine.modelCalls == ["load \(ModelOption.defaultID)"])
    }

    @Test func returningToAModelWhoseLoadFailsStillRetriesIt() async {
        await engine.failLoads(of: ModelOption.defaultID)
        let gate = Gate()
        await engine.holdLoads(at: gate)
        let launch = Task { await controller.loadAtLaunch(microphoneGranted: true) }
        #expect(await gate.waitForArrival())

        controller.select(small)
        let retry = controller.select(ModelOption.defaultID)
        await gate.open()
        await launch.value
        await retry?.value

        #expect(await engine.modelCalls == ["load \(ModelOption.defaultID)", "unload", "load \(ModelOption.defaultID)"])
    }

    /// Parakeet Ultra fails through a real `EngineSwitch`, and the Turbo fallback is held at its gate.
    private func heldFallback() async -> (ModelController, whisper: FakeTranscriptionEngine, parakeet: FakeTranscriptionEngine, gate: Gate, launch: Task<Void, Never>) {
        let (controller, _, whisper, parakeet) = await switchingController()
        preferences.selectedModel = ModelOption.parakeetUltraID
        await parakeet.failLoads(of: ModelOption.parakeetUltraID)
        let gate = Gate()
        await whisper.holdLoads(at: gate)
        let launch = Task { await controller.loadAtLaunch(microphoneGranted: true) }
        #expect(await gate.waitForArrival())
        let deadline = Date().addingTimeInterval(2)
        while controller.attemptedModelID != ModelOption.defaultID && Date() < deadline {
            await Task.yield()
        }
        #expect(controller.attemptedModelID == ModelOption.defaultID)
        return (controller, whisper, parakeet, gate, launch)
    }

    @Test func choosingTheFallbackWhileItLoadsShowsNoWaitAndLoadsNothingMore() async {
        let (controller, whisper, parakeet, gate, launch) = await heldFallback()

        controller.select(ModelOption.defaultID)

        #expect(controller.queuedModelID == nil)
        #expect(controller.loadPhase == .loading(ModelOption.all[0]))
        await gate.open()
        await launch.value
        #expect(await parakeet.modelCalls == ["load \(ModelOption.parakeetUltraID)"])
        #expect(await whisper.modelCalls == ["load \(ModelOption.defaultID)"])
        #expect(controller.loadedModelID == ModelOption.defaultID)
    }

    @Test func choosingTheFailedModelAgainDuringItsFallbackShowsTheWaitAndTriesItOnce() async {
        let (controller, whisper, parakeet, gate, launch) = await heldFallback()

        let retry = controller.select(ModelOption.parakeetUltraID)

        #expect(controller.queuedModelID == ModelOption.parakeetUltraID)
        #expect(controller.loadPhase == .loading(ModelOption.all[0]))
        await gate.open()
        await launch.value
        await retry?.value
        #expect(await parakeet.modelCalls == ["load \(ModelOption.parakeetUltraID)", "load \(ModelOption.parakeetUltraID)"])
        #expect(await whisper.modelCalls == ["load \(ModelOption.defaultID)", "unload", "load \(ModelOption.defaultID)"])
        #expect(controller.queuedModelID == nil)
        #expect(controller.loadedModelID == ModelOption.defaultID)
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
