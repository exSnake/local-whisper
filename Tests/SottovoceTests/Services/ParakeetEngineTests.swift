import Foundation
import Testing
@testable import Sottovoce

struct ParakeetEngineTests {
    private let loader = FakeParakeetLoader()
    private let ultra = ModelOption.parakeetUltraID
    private let oneSecond = AudioData(samples: Array(repeating: 0, count: 16_000))

    private func makeEngine() -> ParakeetEngine {
        ParakeetEngine(
            appendToLog: { _ in },
            loadParakeetModel: { [loader] in try await loader.load($0, progress: $1) }
        )
    }

    private func progress(of engine: ParakeetEngine, count: Int) async -> [Double] {
        var values: [Double] = []
        for await value in engine.loadProgress {
            values.append(value)
            if values.count == count { break }
        }
        return values
    }

    private func request(_ audio: AudioData, language: String = "it", terms: [String] = []) -> TranscriptionRequest {
        TranscriptionRequest(audio: audio, language: language, vocabulary: Vocabulary(terms: terms))
    }

    // MARK: Loading

    @Test func nothingIsLoadedAtFirst() async {
        let engine = makeEngine()
        #expect(await !engine.isModelLoaded)
        #expect(await engine.loadedModelID == nil)
    }

    @Test func successfulLoadReportsTheLoaderProgressByWholePercentsAndTheModel() async {
        await loader.report([0.25, 0.252, 0.5])
        let engine = makeEngine()
        await engine.loadModel(id: ultra)

        #expect(await progress(of: engine, count: 4) == [0, 0.25, 0.5, 1])
        #expect(await engine.isModelLoaded)
        #expect(await engine.loadedModelID == ultra)
        #expect(await loader.requestedIDs == [ultra])
    }

    @Test func progressOfEachComponentRisesAsOneSeriesAndReachesOneOnlyWhenLoaded() async {
        await loader.report([0, 0.5, 1, 0.5, 1, 0.5, 1, 0.5])
        let engine = makeEngine()
        await engine.loadModel(id: ultra)

        #expect(await progress(of: engine, count: 5) == [0, 0, 0.5, 0.99, 1])
    }

    @Test func failedLoadAfterProgressFallsBackToZero() async {
        await loader.report([0, 0.5, 1])
        await loader.fail(for: ultra)
        let engine = makeEngine()
        await engine.loadModel(id: ultra)

        #expect(await progress(of: engine, count: 5) == [0, 0, 0.5, 0.99, 0])
    }

    @Test func failedLoadEndsAtZeroWithNothingLoadedAndNoRetry() async {
        await loader.fail(for: ultra)
        let engine = makeEngine()
        await engine.loadModel(id: ultra)

        #expect(await progress(of: engine, count: 2) == [0, 0])
        #expect(await !engine.isModelLoaded)
        #expect(await engine.loadedModelID == nil)
        #expect(await loader.requestedIDs == [ultra])
    }

    @Test func loadingWhileLoadedIsSkipped() async {
        let engine = makeEngine()
        await engine.loadModel(id: ultra)
        await engine.loadModel(id: ultra)

        #expect(await loader.requestedIDs == [ultra])
    }

    @Test func loadingWhileAnotherLoadRunsIsSkipped() async {
        let gate = Gate()
        await loader.hold(at: gate)
        let engine = makeEngine()
        let first = Task { await engine.loadModel(id: ultra) }
        #expect(await gate.waitForArrival())

        await engine.loadModel(id: ultra)
        await gate.open()
        await first.value

        #expect(await loader.requestedIDs == [ultra])
        #expect(await engine.isModelLoaded)
    }

    @Test func unloadingForgetsTheModelAndAllowsAnotherLoad() async {
        let engine = makeEngine()
        await engine.loadModel(id: ultra)
        await engine.unloadModel()

        #expect(await !engine.isModelLoaded)
        #expect(await engine.loadedModelID == nil)
        await engine.loadModel(id: ultra)
        #expect(await loader.requestedIDs == [ultra, ultra])
    }

    // MARK: Transcription

    @Test func transcribingWithoutAModelThrowsBeforeCheckingTheAudio() async {
        await #expect(throws: TranscriptionError.self) {
            _ = try await makeEngine().transcribe(request(AudioData(samples: [])))
        }
    }

    @Test func tooShortAudioIsRefusedWithoutDecoding() async throws {
        let engine = makeEngine()
        await engine.loadModel(id: ultra)

        do {
            _ = try await engine.transcribe(request(AudioData(samples: Array(repeating: 0, count: 4_000))))
            Issue.record("Short audio was transcribed")
        } catch {
            #expect(error.localizedDescription == TranscriptionError.audioTooShort.localizedDescription)
        }
        #expect(await loader.model.calls.isEmpty)
    }

    @Test func returnsTheTrimmedTextAndPassesTheSamplesAndVocabulary() async throws {
        let engine = makeEngine()
        await engine.loadModel(id: ultra)

        let text = try await engine.transcribe(request(oneSecond, terms: ["Sottovoce", "FluidAudio"]))

        #expect(text == "ciao mondo")
        #expect(await loader.model.calls == [FakeParakeetModel.Call(sampleCount: 16_000, vocabulary: ["Sottovoce", "FluidAudio"])])
    }

    @Test(arguments: ["", "en", "it", "ja"])
    func everyLanguageTranscribesTheSameAudioTheSameWay(_ language: String) async throws {
        let engine = makeEngine()
        await engine.loadModel(id: ultra)

        #expect(try await engine.transcribe(request(oneSecond, language: language)) == "ciao mondo")
    }

    @Test func unloadingDuringATranscriptionLetsItFinish() async throws {
        let gate = Gate()
        await loader.model.hold(at: gate)
        let engine = makeEngine()
        await engine.loadModel(id: ultra)
        let transcription = Task { try await engine.transcribe(request(oneSecond)) }
        #expect(await gate.waitForArrival())

        await engine.unloadModel()
        await gate.open()

        #expect(try await transcription.value == "ciao mondo")
        #expect(await !engine.isModelLoaded)
    }

    // MARK: Real loader

    @Test func realLoaderRefusesAnotherModelWithoutDownloading() async {
        await #expect(throws: TranscriptionError.self) {
            _ = try await FluidAudioParakeetModel.downloadAndLoad(id: ModelOption.whisperTurboID, into: nil, progress: { _, _ in })
        }
    }

    private func downloads(of engine: ParakeetEngine, count: Int) async -> [Bool] {
        var values: [Bool] = []
        for await value in engine.loadActivity {
            #expect(value.modelID == ultra)
            values.append(value.isDownloading)
            if values.count == count { break }
        }
        return values
    }

    @Test func filesArrivingAreADownloadUntilTheLoadEnds() async {
        await loader.report([0.2, 0.4], asDownload: true)
        let engine = makeEngine()
        await engine.loadModel(id: ultra)

        #expect(await downloads(of: engine, count: 4) == [false, true, true, false])
    }

    @Test func aModelAlreadyOnDiskIsNoDownload() async {
        await loader.report([0.5, 0.75])
        let engine = makeEngine()
        await engine.loadModel(id: ultra)

        #expect(await downloads(of: engine, count: 4) == [false, false, false, false])
    }

    @Test func failedLoadLogsTheErrorCodeAndNothingTheErrorCarries() async {
        let secret = "SENTINEL-7f3a"
        let log = LineSink()
        let engine = ParakeetEngine(
            appendToLog: log.write,
            loadParakeetModel: { _, _ in throw URLError.proxyFailure(through: secret) }
        )
        await engine.loadModel(id: ultra)

        #expect(log.all.contains { $0.contains("\(NSURLErrorDomain) \(NSURLErrorCannotConnectToHost)") })
        #expect(log.all.allSatisfy { !$0.contains(secret) })
    }
}
