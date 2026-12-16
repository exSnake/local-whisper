import Testing
@testable import Sottovoce

struct ModelOptionTests {
    private let turbo = "openai_whisper-large-v3-v20240930_turbo_632MB"
    private let ultra = "fluidaudio_parakeet-tdt-ultra"

    @Test func whisperTurboIsTheCompressedLargeV3Turbo() {
        #expect(ModelOption.whisperTurboID == turbo)
    }

    @Test(arguments: ["en", "", "it", "de", "es", "fr", "uk"])
    func defaultModelIsParakeetUltraForALanguageItCovers(_ language: String) {
        #expect(ModelOption.defaultID(language: language) == ultra)
    }

    @Test(arguments: ["zh", "ja", "ko"])
    func defaultModelIsWhisperTurboForALanguageParakeetDoesNotCover(_ language: String) {
        #expect(ModelOption.defaultID(language: language) == turbo)
    }

    @Test func defaultModelIsListedFirst() {
        #expect(ModelOption.all.first?.id == ModelOption.defaultID(language: "en"))
    }

    @Test func parakeetUltraFallsBackToWhisperTurbo() {
        #expect(ModelOption.fallbackID(for: ultra) == turbo)
    }

    @Test func whisperTurboFallsBackToParakeetUltra() {
        #expect(ModelOption.fallbackID(for: turbo) == ultra)
    }

    @Test(arguments: ["openai_whisper-small_216MB", "openai_whisper-large-v3-v20240930_626MB", "openai_whisper-base"])
    func everyOtherModelFallsBackToWhisperTurbo(_ id: String) {
        #expect(ModelOption.fallbackID(for: id) == turbo)
    }

    @Test func offeredModelsInDisplayOrder() {
        #expect(ModelOption.all.map(\.id) == [
            "fluidaudio_parakeet-tdt-ultra",
            "openai_whisper-large-v3-v20240930_turbo_632MB",
            "openai_whisper-large-v3-v20240930_turbo",
            "openai_whisper-large-v3-v20240930_626MB",
            "openai_whisper-large-v3-v20240930",
            "openai_whisper-small_216MB",
            "openai_whisper-medium",
        ])
    }

    @Test func modelIdsAreUnique() {
        let ids = ModelOption.all.map(\.id)
        #expect(Set(ids).count == ids.count)
    }

    @Test func everyListedModelIsOffered() {
        for option in ModelOption.all {
            #expect(ModelOption.isOffered(option.id))
        }
    }

    @Test func parakeetUltraRunsOnParakeetAndDetectsTheLanguageItself() throws {
        let parakeet = try #require(ModelOption.all.first { $0.id == ModelOption.parakeetUltraID })
        #expect(parakeet.engine == .parakeet)
        #expect(!parakeet.acceptsLanguageChoice)
    }

    @Test func whisperModelsRunOnWhisperAndAcceptALanguageChoice() {
        let whisper = ModelOption.all.filter { $0.id.hasPrefix("openai_whisper-") }
        #expect(whisper.count == ModelOption.all.count - 1)
        for option in whisper {
            #expect(option.engine == .whisper)
            #expect(option.acceptsLanguageChoice)
        }
    }

    @Test(arguments: ["", "openai_whisper-base", "openai_whisper-large-v3", "OPENAI_WHISPER-MEDIUM"])
    func unlistedIdIsNotOffered(_ id: String) {
        #expect(!ModelOption.isOffered(id))
    }
}
