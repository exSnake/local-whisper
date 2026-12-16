import Testing
@testable import Sottovoce

@Suite(.timeLimit(.minutes(1)))
@MainActor
struct ModelSelectionDuringDictationTests {
    private let harness = DictationHarness()
    private let small = "openai_whisper-small_216MB"

    @Test func dictationIsTranscribedWithTheModelLoadedAtItsStart() async {
        let models = ModelController(
            engine: harness.transcriber,
            preferences: harness.preferences,
            dictation: harness.session,
            catalog: ModelOption.all,
            report: { _ in }
        )
        await harness.transcriber.setModelLoaded(false)
        await models.loadAtLaunch(microphoneGranted: true)
        let gate = Gate()
        await harness.transcriber.holdLoads(at: gate)
        await harness.coordinator.startRecordingIfIdle()

        let reload = models.select(small)
        await harness.coordinator.stopRecordingAndTranscribe()

        #expect(await harness.injector.injections.map(\.text) == ["hello world"])
        #expect(await gate.waitForArrival())
        #expect(await harness.transcriber.modelCalls == ["load \(ModelOption.parakeetUltraID)", "unload", "load \(small)"])
        await gate.open()
        await reload?.value
        #expect(models.loadedModelID == small)
    }
}
