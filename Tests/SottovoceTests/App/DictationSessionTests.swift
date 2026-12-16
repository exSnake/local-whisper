import Testing
@testable import Sottovoce

@MainActor
struct DictationSessionTests {
    @Test func publishesEveryChange() {
        let session = DictationSession()
        let recorder = EventRecorder()
        let subscription = session.objectWillChange.sink { recorder.record("change") }

        session.state = .recording
        session.errorMessage = "detail"
        session.lastTranscription = "text"

        #expect(recorder.events == ["change", "change", "change"])
        subscription.cancel()
    }
}
