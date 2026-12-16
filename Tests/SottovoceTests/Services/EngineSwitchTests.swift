import Foundation
import Testing
@testable import Sottovoce

struct EngineSwitchTests {
    private let whisper = FakeTranscriptionEngine(log: CallLog())
    private let parakeet = FakeTranscriptionEngine(log: CallLog())
    private let turbo = ModelOption.whisperTurboID
    private let small = "openai_whisper-small_216MB"
    private let ultra = ModelOption.parakeetUltraID
    private let oneSecond = TranscriptionRequest(
        audio: AudioData(samples: Array(repeating: 0, count: 16_000)),
        language: "",
        vocabulary: Vocabulary()
    )

    init() async {
        await whisper.setModelLoaded(false)
        await parakeet.setModelLoaded(false)
        await whisper.respond(with: "from whisper")
        await parakeet.respond(with: "from parakeet")
    }

    private func makeSwitch() -> EngineSwitch {
        EngineSwitch(engines: [.whisper: whisper, .parakeet: parakeet], catalog: ModelOption.all)
    }

    @Test func nothingIsLoadedAtFirst() async {
        let engines = makeSwitch()
        #expect(await !engines.isModelLoaded)
        #expect(await engines.loadedModelID == nil)
        await #expect(throws: TranscriptionError.self) {
            _ = try await engines.transcribe(oneSecond)
        }
    }

    @Test func eachModelLoadsOnItsOwnEngine() async throws {
        let engines = makeSwitch()
        await engines.loadModel(id: ultra)

        #expect(await parakeet.modelCalls == ["load \(ultra)"])
        #expect(await whisper.modelCalls.isEmpty)
        #expect(await engines.isModelLoaded)
        #expect(await engines.loadedModelID == ultra)
        #expect(try await engines.transcribe(oneSecond) == "from parakeet")
    }

    @Test func switchingEnginesUnloadsTheActiveOneAndLoadsTheOther() async throws {
        let engines = makeSwitch()
        await engines.loadModel(id: turbo)
        await engines.unloadModel()
        await engines.loadModel(id: ultra)

        #expect(await whisper.modelCalls == ["load \(turbo)", "unload"])
        #expect(await parakeet.modelCalls == ["load \(ultra)"])
        #expect(await engines.loadedModelID == ultra)
        #expect(try await engines.transcribe(oneSecond) == "from parakeet")

        await engines.unloadModel()
        await engines.loadModel(id: small)
        #expect(await parakeet.modelCalls == ["load \(ultra)", "unload"])
        #expect(await whisper.modelCalls == ["load \(turbo)", "unload", "load \(small)"])
        #expect(try await engines.transcribe(oneSecond) == "from whisper")
    }

    @Test func failedParakeetLoadFallsBackToWhisperTurbo() async throws {
        await parakeet.failLoads(of: ultra)
        let engines = makeSwitch()
        await engines.loadModel(id: ultra)

        #expect(await parakeet.modelCalls == ["load \(ultra)"])
        #expect(await whisper.modelCalls == ["load \(turbo)"])
        #expect(await engines.loadedModelID == turbo)
        #expect(try await engines.transcribe(oneSecond) == "from whisper")
    }

    @Test func failedWhisperTurboLoadFallsBackToParakeetUltra() async throws {
        await whisper.failLoads(of: turbo)
        let engines = makeSwitch()
        await engines.loadModel(id: turbo)

        #expect(await whisper.modelCalls == ["load \(turbo)"])
        #expect(await parakeet.modelCalls == ["load \(ultra)"])
        #expect(await engines.loadedModelID == ultra)
        #expect(try await engines.transcribe(oneSecond) == "from parakeet")
    }

    @Test func failedLoadOfAnotherWhisperModelFallsBackToWhisperTurbo() async {
        await whisper.failLoads(of: small)
        let engines = makeSwitch()
        await engines.loadModel(id: small)

        #expect(await whisper.modelCalls == ["load \(small)", "load \(turbo)"])
        #expect(await parakeet.modelCalls.isEmpty)
        #expect(await engines.loadedModelID == turbo)
    }

    @Test func aFailedFallbackIsNotFollowedByAnotherLoad() async {
        await parakeet.failLoads(of: ultra)
        await whisper.failLoads(of: turbo)
        let engines = makeSwitch()
        await engines.loadModel(id: ultra)

        #expect(await parakeet.modelCalls == ["load \(ultra)"])
        #expect(await whisper.modelCalls == ["load \(turbo)"])
        #expect(await !engines.isModelLoaded)
        #expect(await engines.loadedModelID == nil)
    }

    @Test func aFailedFallbackOfAnotherWhisperModelIsNotFollowedByAnotherLoad() async {
        await whisper.failLoads(of: small)
        await whisper.failLoads(of: turbo)
        let engines = makeSwitch()
        await engines.loadModel(id: small)

        #expect(await whisper.modelCalls == ["load \(small)", "load \(turbo)"])
        #expect(await parakeet.modelCalls.isEmpty)
        #expect(await !engines.isModelLoaded)
    }

    @Test func unknownIdLoadsTheFallbackModel() async {
        let engines = makeSwitch()
        await engines.loadModel(id: "openai_whisper-base")

        #expect(await whisper.modelCalls == ["load \(turbo)"])
        #expect(await engines.loadedModelID == turbo)
    }

    @Test func loadingWhileLoadedIsIgnored() async {
        let engines = makeSwitch()
        await engines.loadModel(id: turbo)
        await engines.loadModel(id: ultra)

        #expect(await parakeet.modelCalls.isEmpty)
        #expect(await engines.loadedModelID == turbo)
    }

    @Test func loadingWhileAnotherLoadRunsIsIgnored() async {
        let gate = Gate()
        await whisper.holdLoads(at: gate)
        let engines = makeSwitch()
        let first = Task { await engines.loadModel(id: turbo) }
        #expect(await gate.waitForArrival())

        await engines.loadModel(id: ultra)
        await gate.open()
        await first.value

        #expect(await parakeet.modelCalls.isEmpty)
        #expect(await engines.loadedModelID == turbo)
    }

    @Test func unloadingReportsNoModelFromItsStart() async {
        let engines = makeSwitch()
        await engines.loadModel(id: turbo)
        let gate = Gate()
        await whisper.holdUnloads(at: gate)

        let unload = Task { await engines.unloadModel() }
        #expect(await gate.waitForArrival())

        #expect(await !engines.isModelLoaded)
        #expect(await engines.loadedModelID == nil)
        await gate.open()
        await unload.value
    }

    @Test func forwardsTheProgressOfEveryEngine() async {
        let engines = makeSwitch()
        await whisper.reportProgress(0.5)
        var values: [Double] = []
        for await value in engines.loadProgress {
            values.append(value)
            if values.count == 1 {
                await parakeet.reportProgress(0.25)
            } else {
                break
            }
        }
        #expect(values == [0.5, 0.25])
    }

    @Test func forwardsTheAttemptsOfEveryEngineThroughAFallback() async {
        await parakeet.failLoads(of: ultra)
        let engines = makeSwitch()
        await engines.loadModel(id: ultra)

        var values: [String] = []
        for await value in engines.loadActivity {
            values.append(value.modelID)
            if values.count == 2 { break }
        }
        #expect(Set(values) == [ultra, turbo])
    }
}
