import Foundation
import Testing
import WhisperKit
@testable import Sottovoce

struct WhisperEnginePrivacyTests {
    private let secret = "SENTINEL-7f3a"
    private let console = LineSink()
    private let file = LineSink()
    private let loader = FakeWhisperLoader()

    @Test func dictationWithAPrivateTermWritesNeitherTheTermNorTheTranscript() async throws {
        loader.model.segments = ["Call \(secret) tomorrow"]
        let engine = WhisperEngine(
            console: console.write,
            appendToLog: file.write,
            loadWhisperModel: { [loader] in try await loader.load($0, progress: $1) }
        )
        await engine.loadModel(id: "openai_whisper-small_216MB")

        let text = try await engine.transcribe(TranscriptionRequest(
            audio: AudioData(samples: Array(repeating: 0, count: 16_000)),
            language: "en",
            vocabulary: Vocabulary(terms: [secret])
        ))

        #expect(text.contains(secret))
        #expect(loader.model.encodedTexts == [" \(secret)"])
        #expect(!console.all.isEmpty)
        #expect(!file.all.isEmpty)
        #expect((console.all + file.all).allSatisfy { !$0.contains(secret) })
    }

    @Test func whisperKitLogsNothingWhileLoadingOrDecoding() {
        let configuration = WhisperEngine.sdkConfiguration(modelFolder: "/models/small")
        let options = WhisperEngine.decodingOptions(language: "en", promptTokens: [1, 2])

        #expect(configuration.modelFolder == "/models/small")
        #expect(!configuration.verbose)
        #expect(configuration.logLevel == .none)
        #expect(!options.verbose)
    }

    @Test func failedLoadLogsTheErrorCodeAndNothingTheErrorCarries() async {
        let engine = WhisperEngine(
            console: console.write,
            appendToLog: file.write,
            loadWhisperModel: { [secret] _, _ in throw URLError.proxyFailure(through: secret) }
        )
        await engine.loadModel(id: "openai_whisper-small_216MB")

        #expect(file.all.contains { $0.contains("\(NSURLErrorDomain) \(NSURLErrorCannotConnectToHost)") })
        #expect((console.all + file.all).allSatisfy { !$0.contains(secret) })
    }
}
