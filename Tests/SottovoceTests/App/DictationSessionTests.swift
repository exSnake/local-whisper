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

    @Test func isBusyFromTheStartChecksUntilIdleOrError() {
        let session = DictationSession()
        var published: [Bool] = []
        let subscription = session.busyChanges.sink { published.append($0) }

        session.isStarting = true
        session.state = .recording
        session.isStarting = false
        session.state = .transcribing
        #expect(session.isBusy)
        session.state = .idle
        session.isStarting = true
        session.state = .error("Model not loaded")
        session.isStarting = false

        #expect(!session.isBusy)
        #expect(published == [false, true, false, true, false])
        subscription.cancel()
    }
}
