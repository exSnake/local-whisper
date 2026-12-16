import Foundation
import Testing
@testable import Sottovoce

struct WhisperDecodingTests {
    private let loader = FakeWhisperLoader()
    private let oneSecond = AudioData(samples: Array(repeating: 0, count: 16_000))

    private func loadedService() async -> WhisperEngine {
        let service = WhisperEngine(console: { _ in }, appendToLog: { _ in }, loadWhisperModel: { [loader] in try await loader.load($0, progress: $1) })
        await service.loadModel(id: "openai_whisper-small_216MB")
        return service
    }

    @Test func emptyLanguageAsksForDetection() async throws {
        _ = try await loadedService().transcribe(TranscriptionRequest(audio: oneSecond, language: "", vocabulary: Vocabulary()))

        let options = try #require(loader.model.decodingOptions.first)
        #expect(options.language == nil)
        #expect(options.detectLanguage)
    }

    @Test(arguments: ["it", "en"])
    func chosenLanguageTurnsDetectionOff(_ code: String) async throws {
        _ = try await loadedService().transcribe(TranscriptionRequest(audio: oneSecond, language: code, vocabulary: Vocabulary()))

        let options = try #require(loader.model.decodingOptions.first)
        #expect(options.language == code)
        #expect(!options.detectLanguage)
    }

    @Test func promptIsEncodedWithALeadingSpace() async throws {
        _ = try await loadedService().transcribe(TranscriptionRequest(audio: oneSecond, language: "it", vocabulary: Vocabulary(terms: ["Sottovoce", "WhisperKit"])))
        #expect(loader.model.encodedTexts == [" Sottovoce, WhisperKit"])
    }

    @Test func specialTokensAreRemovedFromThePrompt() async throws {
        loader.model.tokens = [10, 50_256, 50_257, 20, 50_300]
        _ = try await loadedService().transcribe(TranscriptionRequest(audio: oneSecond, language: "it", vocabulary: Vocabulary(terms: ["Sottovoce"])))

        #expect(loader.model.decodingOptions.first?.promptTokens == [10, 50_256, 20])
    }

    @Test func modelWithoutATokenizerDecodesWithoutAPrompt() async throws {
        loader.model.tokens = nil
        _ = try await loadedService().transcribe(TranscriptionRequest(audio: oneSecond, language: "it", vocabulary: Vocabulary(terms: ["Sottovoce"])))

        let options = try #require(loader.model.decodingOptions.first)
        #expect(options.promptTokens == nil)
    }

    @Test(arguments: [nil, ""] as [String?])
    func missingOrEmptyPromptIsNotEncoded(_ prompt: String?) async throws {
        _ = try await loadedService().transcribe(TranscriptionRequest(audio: oneSecond, language: "it", vocabulary: Vocabulary(terms: prompt.map { [$0] } ?? [])))

        #expect(loader.model.encodedTexts.isEmpty)
        #expect(loader.model.decodingOptions.first?.promptTokens == nil)
    }

    @Test func segmentsAreJoinedWithSpacesAndTrimmed() async throws {
        loader.model.segments = ["  Ciao", "mondo.\n", "Come va?", ""]
        let text = try await loadedService().transcribe(TranscriptionRequest(audio: oneSecond, language: "it", vocabulary: Vocabulary()))
        #expect(text == "Ciao mondo.\n Come va?")
    }

    @Test func audioUnderHalfASecondIsRefused() async {
        let service = await loadedService()
        do {
            _ = try await service.transcribe(TranscriptionRequest(audio: AudioData(samples: Array(repeating: 0, count: 7_999)), language: "it", vocabulary: Vocabulary()))
            Issue.record("transcribe accepted 7,999 samples")
        } catch {
            #expect(error.localizedDescription == "Audio is too short to transcribe")
        }
        #expect(loader.model.decodingOptions.isEmpty)
    }
}
