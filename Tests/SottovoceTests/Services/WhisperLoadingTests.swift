import Foundation
import Testing
@testable import Sottovoce

@Suite(.timeLimit(.minutes(1)))
struct WhisperLoadingTests {
    private let loader = FakeWhisperLoader()
    private let small = "openai_whisper-small_216MB"
    private let turbo = "openai_whisper-large-v3-v20240930_turbo_632MB"

    private func makeService() -> WhisperEngine {
        WhisperEngine(console: { _ in }, appendToLog: { _ in }, loadWhisperModel: { [loader] in try await loader.load($0, progress: $1) })
    }

    private func progress(of service: WhisperEngine, count: Int) async -> [Double] {
        var values: [Double] = []
        let stream = service.loadProgress
        for await value in stream {
            values.append(value)
            if values.count == count { break }
        }
        return values
    }

    @Test func successfulLoadReportsTheDownloadByWholePercentsOfItsShareAndTheModel() async {
        await loader.report([0.25, 0.252, 0.5, 1])
        let service = makeService()
        await service.loadModel(id: small)

        #expect(await progress(of: service, count: 5) == [0, 0.2, 0.4, 0.8, 1])
        #expect(await service.isModelLoaded)
        #expect(await service.loadedModelID == small)
        #expect(await loader.requestedIDs == [small])
    }

    @Test func downloadProgressNeverGoesBackAndReachesOneOnlyWhenLoaded() async {
        await loader.report([0.5, 0.25, 1, 0.75])
        let service = makeService()
        await service.loadModel(id: small)

        #expect(await progress(of: service, count: 4) == [0, 0.4, 0.8, 1])
    }

    @Test func failedLoadAfterDownloadProgressFallsBackToZero() async {
        await loader.report([0.5, 1])
        await loader.fail(for: turbo)
        let service = makeService()
        await service.loadModel(id: turbo)

        #expect(await progress(of: service, count: 4) == [0, 0.4, 0.8, 0])
        #expect(await !service.isModelLoaded)
    }

    @Test func failedModelFallsBackToTheDefaultOnce() async {
        await loader.fail(for: small)
        let service = makeService()
        await service.loadModel(id: small)

        #expect(await progress(of: service, count: 3) == [0, 0, 1])
        #expect(await service.loadedModelID == turbo)
        #expect(await loader.requestedIDs == [small, turbo])
    }

    @Test func failingFallbackEndsAtZeroWithNothingLoaded() async {
        await loader.fail(for: small)
        await loader.fail(for: turbo)
        let service = makeService()
        await service.loadModel(id: small)

        #expect(await progress(of: service, count: 3) == [0, 0, 0])
        #expect(await !service.isModelLoaded)
        #expect(await service.loadedModelID == nil)
        #expect(await loader.requestedIDs == [small, turbo])
    }

    @Test func failingDefaultIsNotRetried() async {
        await loader.fail(for: turbo)
        let service = makeService()
        await service.loadModel(id: turbo)

        #expect(await progress(of: service, count: 2) == [0, 0])
        #expect(await loader.requestedIDs == [turbo])
    }

    @Test func loadingWhileLoadedIsSkipped() async {
        let service = makeService()
        await service.loadModel(id: small)
        await service.loadModel(id: turbo)

        #expect(await service.loadedModelID == small)
        #expect(await loader.requestedIDs == [small])
    }

    @Test func loadingWhileAnotherLoadRunsIsSkipped() async {
        let gate = Gate()
        await loader.hold(at: gate)
        let service = makeService()
        let first = Task { await service.loadModel(id: small) }
        #expect(await gate.waitForArrival())

        await service.loadModel(id: turbo)
        await gate.open()
        await first.value

        #expect(await service.loadedModelID == small)
        #expect(await loader.requestedIDs == [small])
    }

    @Test func unloadingForgetsTheModelAndAllowsAnotherLoad() async {
        let service = makeService()
        await service.loadModel(id: small)
        await service.unloadModel()

        #expect(await !service.isModelLoaded)
        #expect(await service.loadedModelID == nil)

        await service.loadModel(id: turbo)
        #expect(await service.loadedModelID == turbo)
    }

    private func attempts(of service: WhisperEngine, count: Int) async -> [ModelLoadActivity] {
        var values: [ModelLoadActivity] = []
        for await value in service.loadActivity {
            values.append(value)
            if values.count == count { break }
        }
        return values
    }

    @Test func filesArrivingAreADownloadUntilTheyAreAllOnDisk() async {
        await loader.report([0.25, 1])
        let service = makeService()
        await service.loadModel(id: small)

        #expect(await attempts(of: service, count: 4) == [
            ModelLoadActivity(modelID: small, isDownloading: false),
            ModelLoadActivity(modelID: small, isDownloading: true),
            ModelLoadActivity(modelID: small, isDownloading: false),
            ModelLoadActivity(modelID: small, isDownloading: false),
        ])
    }

    @Test func aModelAlreadyOnDiskIsNoDownload() async {
        await loader.report([1])
        let service = makeService()
        await service.loadModel(id: small)

        #expect(await attempts(of: service, count: 3).map(\.isDownloading) == [false, false, false])
    }

    @Test func theFallbackIsReportedAsItsOwnAttempt() async {
        await loader.fail(for: small)
        await loader.report([0.5])
        let service = makeService()
        await service.loadModel(id: small)

        #expect(await attempts(of: service, count: 6) == [
            ModelLoadActivity(modelID: small, isDownloading: false),
            ModelLoadActivity(modelID: small, isDownloading: true),
            ModelLoadActivity(modelID: small, isDownloading: false),
            ModelLoadActivity(modelID: turbo, isDownloading: false),
            ModelLoadActivity(modelID: turbo, isDownloading: true),
            ModelLoadActivity(modelID: turbo, isDownloading: false),
        ])
    }
}
