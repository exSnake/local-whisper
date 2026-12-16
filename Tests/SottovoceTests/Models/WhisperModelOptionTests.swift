import Testing
@testable import Sottovoce

struct WhisperModelOptionTests {
    @Test func defaultModelIsTheCompressedLargeV3Turbo() {
        #expect(TranscriptionService.defaultModel == "openai_whisper-large-v3-v20240930_turbo_632MB")
    }

    @Test func defaultModelIsListedFirst() {
        #expect(WhisperModelOption.all.first?.id == TranscriptionService.defaultModel)
    }

    @Test func offeredModelsInDisplayOrder() {
        #expect(WhisperModelOption.all.map(\.id) == [
            "openai_whisper-large-v3-v20240930_turbo_632MB",
            "openai_whisper-large-v3-v20240930_turbo",
            "openai_whisper-large-v3-v20240930_626MB",
            "openai_whisper-large-v3-v20240930",
            "openai_whisper-small_216MB",
            "openai_whisper-medium",
        ])
    }

    @Test func modelIdsAreUnique() {
        let ids = WhisperModelOption.all.map(\.id)
        #expect(Set(ids).count == ids.count)
    }

    @Test func everyListedModelIsOffered() {
        for option in WhisperModelOption.all {
            #expect(WhisperModelOption.isOffered(option.id))
        }
    }

    @Test(arguments: ["", "openai_whisper-base", "openai_whisper-large-v3", "OPENAI_WHISPER-MEDIUM"])
    func unlistedIdIsNotOffered(_ id: String) {
        #expect(!WhisperModelOption.isOffered(id))
    }
}
