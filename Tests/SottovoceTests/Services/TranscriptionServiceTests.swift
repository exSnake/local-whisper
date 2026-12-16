import Testing
import WhisperKit
@testable import Sottovoce

struct TranscriptionServiceTests {
    @Test func autoDetectSetsNoLanguageAndAsksForDetection() {
        let options = TranscriptionService.decodingOptions(language: "", promptTokens: nil)
        #expect(options.language == nil)
        #expect(options.detectLanguage)
    }

    @Test(arguments: ["it", "en", "zh", "es", "fr", "de", "ja", "ko"])
    func chosenLanguageIsFixedWithoutDetection(_ code: String) {
        let options = TranscriptionService.decodingOptions(language: code, promptTokens: nil)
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
        let options = TranscriptionService.decodingOptions(language: "it", promptTokens: [11, 22])
        #expect(options.task == .transcribe)
        #expect(options.skipSpecialTokens)
        #expect(options.withoutTimestamps)
        #expect(options.promptTokens == [11, 22])
    }

    @Test func nothingIsLoadedAtFirst() async {
        let service = TranscriptionService()
        #expect(await !service.isModelLoaded)
        #expect(await service.loadedModelName == nil)
    }

    @Test func transcribingWithoutAModelThrowsBeforeCheckingTheAudio() async {
        let service = TranscriptionService()
        do {
            _ = try await service.transcribe(AudioData(samples: []), language: "", prompt: nil)
            Issue.record("transcribe returned without a model")
        } catch {
            #expect(error.localizedDescription == "Whisper model is not loaded")
        }
    }

    @Test func errorDescriptions() {
        #expect(TranscriptionError.modelNotLoaded.errorDescription == "Whisper model is not loaded")
        #expect(TranscriptionError.audioTooShort.errorDescription == "Audio is too short to transcribe")
        #expect(TranscriptionError.transcriptionFailed("x").errorDescription == "Transcription failed: x")
    }
}
