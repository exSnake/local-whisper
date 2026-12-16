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
        catalog: WhisperModelOption.all,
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
        await engine.failLoads(of: WhisperModelOption.defaultID)
        await controller.loadAtLaunch(microphoneGranted: true)

        #expect(!controller.isModelLoaded)
        #expect(recorder.events.last == "[AppDelegate] ✅ Model load complete - isModelLoaded: false")
    }

    // MARK: Selection

    @Test func selectingTheLoadedModelDoesNothing() async {
        await controller.loadAtLaunch(microphoneGranted: true)

        #expect(controller.select(WhisperModelOption.defaultID) == nil)
        #expect(await engine.modelCalls == ["load \(WhisperModelOption.defaultID)"])
    }

    @Test func selectingTheUnloadedSelectedModelRetriesIt() async {
        await controller.select(WhisperModelOption.defaultID)?.value

        #expect(await engine.modelCalls == ["unload", "load \(WhisperModelOption.defaultID)"])
        #expect(controller.isModelLoaded)
    }

    @Test func selectingAnotherModelSavesItThenUnloadsAndLoads() async {
        await controller.loadAtLaunch(microphoneGranted: true)
        let reload = controller.select(small)

        #expect(preferences.selectedModel == small)
        #expect(store.defaults.string(forKey: "selectedModel") == small)
        await reload?.value
        #expect(await engine.modelCalls == ["load \(WhisperModelOption.defaultID)", "unload", "load \(small)"])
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
        #expect(await engine.loadedModelID == WhisperModelOption.defaultID)
        #expect(controller.isModelLoaded)
        #expect(await engine.modelCalls == ["load \(WhisperModelOption.defaultID)", "unload", "skip \(small)"])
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

    @Test func offersTheCatalogItWasGiven() {
        #expect(controller.catalog.map(\.id) == WhisperModelOption.all.map(\.id))
    }
}
