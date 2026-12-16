import Testing
@testable import Sottovoce

struct TranscriptionStateTests {
    @Test func descriptions() {
        #expect(TranscriptionState.idle.description == "Ready")
        #expect(TranscriptionState.recording.description == "Recording...")
        #expect(TranscriptionState.transcribing.description == "Transcribing...")
        #expect(TranscriptionState.error("boom").description == "Error: boom")
    }

    @Test func errorsAreEqualOnlyWithTheSameMessage() {
        #expect(TranscriptionState.error("a") == .error("a"))
        #expect(TranscriptionState.error("a") != .error("b"))
        #expect(TranscriptionState.idle != .error(""))
        #expect(TranscriptionState.recording != .transcribing)
    }
}
