import Testing
@testable import Sottovoce

struct ModelOptionTests {
    @Test func defaultModelIsTheCompressedLargeV3Turbo() {
        #expect(ModelOption.defaultID == "openai_whisper-large-v3-v20240930_turbo_632MB")
    }

    @Test func defaultModelIsListedFirst() {
        #expect(ModelOption.all.first?.id == ModelOption.defaultID)
    }

    @Test func offeredModelsInDisplayOrder() {
        #expect(ModelOption.all.map(\.id) == [
            "openai_whisper-large-v3-v20240930_turbo_632MB",
            "fluidaudio_parakeet-tdt-ultra",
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

    @Test func defaultModelRunsOnWhisper() {
        #expect(ModelOption.all.first?.engine == .whisper)
    }

    @Test(arguments: ["", "openai_whisper-base", "openai_whisper-large-v3", "OPENAI_WHISPER-MEDIUM"])
    func unlistedIdIsNotOffered(_ id: String) {
        #expect(!ModelOption.isOffered(id))
    }
}
