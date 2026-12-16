import Testing
import WhisperKit
@testable import Sottovoce

struct WhisperEngineTests {
    @Test func autoDetectSetsNoLanguageAndAsksForDetection() {
        let options = WhisperEngine.decodingOptions(language: "", promptTokens: nil)
        #expect(options.language == nil)
        #expect(options.detectLanguage)
    }

    @Test(arguments: ["it", "en", "zh", "es", "fr", "de", "ja", "ko"])
    func chosenLanguageIsFixedWithoutDetection(_ code: String) {
        let options = WhisperEngine.decodingOptions(language: code, promptTokens: nil)
        #expect(options.language == code)
        #expect(!options.detectLanguage)
    }

    @Test(arguments: ["it", "en", "zh", "es", "fr", "de", "ja", "ko"])
    func languageCodesOfferedInSettingsAreKnownToWhisper(_ code: String) {
        #expect(Constants.languageCodes.contains(code))
    }

    @Test func italianIsAWhisperLanguage() {
        #expect(Constants.languages["italian"] == "it")
    }

    @Test func decodingTranscribesWithoutTimestampsOrSpecialTokens() {
        let options = WhisperEngine.decodingOptions(language: "it", promptTokens: [11, 22])
        #expect(options.task == .transcribe)
        #expect(options.skipSpecialTokens)
        #expect(options.withoutTimestamps)
        #expect(options.promptTokens == [11, 22])
    }

    @Test func nothingIsLoadedAtFirst() async {
        let service = WhisperEngine(console: { _ in }, appendToLog: { _ in })
        #expect(await !service.isModelLoaded)
        #expect(await service.loadedModelID == nil)
    }

    @Test func transcribingWithoutAModelThrowsBeforeCheckingTheAudio() async {
        let service = WhisperEngine(console: { _ in }, appendToLog: { _ in })
        do {
            _ = try await service.transcribe(TranscriptionRequest(audio: AudioData(samples: []), language: "", vocabulary: Vocabulary()))
            Issue.record("transcribe returned without a model")
        } catch {
            #expect(error.localizedDescription == "The transcription model is not loaded")
        }
    }

    @Test func errorDescriptions() {
        #expect(TranscriptionError.modelNotLoaded.errorDescription == "The transcription model is not loaded")
        #expect(TranscriptionError.audioTooShort.errorDescription == "Audio is too short to transcribe")
    }
}
