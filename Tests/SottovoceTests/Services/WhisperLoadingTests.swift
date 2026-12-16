import Foundation
import Testing
@testable import Sottovoce

struct WhisperLoadingTests {
    private let loader = FakeWhisperLoader()
    private let small = "openai_whisper-small_216MB"
    private let turbo = "openai_whisper-large-v3-v20240930_turbo_632MB"

    private func makeService() -> TranscriptionService {
        TranscriptionService(appendToLog: { _ in }, loadWhisperModel: { [loader] in try await loader.load($0) })
    }

    private func progress(of service: TranscriptionService, count: Int) async -> [Double] {
        var values: [Double] = []
        let stream = await service.loadProgressStream
        for await value in stream {
            values.append(value)
            if values.count == count { break }
        }
        return values
    }

    @Test func successfulLoadReportsProgressAndTheModel() async {
        let service = makeService()
        await service.loadModel(modelName: small)

        #expect(await progress(of: service, count: 3) == [0, 0.1, 1])
        #expect(await service.isModelLoaded)
        #expect(await service.loadedModelName == small)
        #expect(await loader.requestedIDs == [small])
    }

    @Test func failedModelFallsBackToTheDefaultOnce() async {
        await loader.fail(for: small)
        let service = makeService()
        await service.loadModel(modelName: small)

        #expect(await progress(of: service, count: 5) == [0, 0.1, 0, 0.1, 1])
        #expect(await service.loadedModelName == turbo)
        #expect(await loader.requestedIDs == [small, turbo])
    }

    @Test func failingFallbackEndsAtZeroWithNothingLoaded() async {
        await loader.fail(for: small)
        await loader.fail(for: turbo)
        let service = makeService()
        await service.loadModel(modelName: small)

        #expect(await progress(of: service, count: 5) == [0, 0.1, 0, 0.1, 0])
        #expect(await !service.isModelLoaded)
        #expect(await service.loadedModelName == nil)
        #expect(await loader.requestedIDs == [small, turbo])
    }

    @Test func failingDefaultIsNotRetried() async {
        await loader.fail(for: turbo)
        let service = makeService()
        await service.loadModel(modelName: turbo)

        #expect(await progress(of: service, count: 3) == [0, 0.1, 0])
        #expect(await loader.requestedIDs == [turbo])
    }

    @Test func loadingWhileLoadedIsSkipped() async {
        let service = makeService()
        await service.loadModel(modelName: small)
        await service.loadModel(modelName: turbo)

        #expect(await service.loadedModelName == small)
        #expect(await loader.requestedIDs == [small])
    }

    @Test func loadingWhileAnotherLoadRunsIsSkipped() async {
        let gate = Gate()
        await loader.hold(at: gate)
        let service = makeService()
        let first = Task { await service.loadModel(modelName: small) }
        #expect(await gate.waitForArrival())

        await service.loadModel(modelName: turbo)
        await gate.open()
        await first.value

        #expect(await service.loadedModelName == small)
        #expect(await loader.requestedIDs == [small])
    }

    @Test func unloadingForgetsTheModelAndAllowsAnotherLoad() async {
        let service = makeService()
        await service.loadModel(modelName: small)
        await service.unloadModel()

        #expect(await !service.isModelLoaded)
        #expect(await service.loadedModelName == nil)

        await service.loadModel(modelName: turbo)
        #expect(await service.loadedModelName == turbo)
    }
}
