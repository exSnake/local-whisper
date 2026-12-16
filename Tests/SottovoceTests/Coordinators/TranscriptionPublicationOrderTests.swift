import Combine
import Foundation
import Testing
@testable import Sottovoce

/// The order in which the coordinator publishes the state, the error detail and the last result,
/// as seen by subscribers such as the menu, the indicator and the hotkey gesture.
@Suite(.timeLimit(.minutes(1)))
@MainActor
struct TranscriptionPublicationOrderTests {
    private let harness = DictationHarness()
    private let recorder = EventRecorder()
    private var subscriptions = Set<AnyCancellable>()

    init() {
        let recorder = self.recorder
        harness.appState.$transcriptionState
            .dropFirst()
            .sink { recorder.record("state \($0)") }
            .store(in: &subscriptions)
        harness.appState.$errorMessage
            .dropFirst()
            .sink { recorder.record("error \($0 ?? "nil")") }
            .store(in: &subscriptions)
        harness.appState.$lastTranscription
            .dropFirst()
            .sink { recorder.record("last \($0)") }
            .store(in: &subscriptions)
    }

    @Test func dictationPublishesTheStateBeforeClearingTheError() async {
        await harness.coordinator.startRecordingIfIdle()
        await harness.coordinator.stopRecordingAndTranscribe()

        #expect(recorder.events == [
            "state \(TranscriptionState.recording)", "error nil",
            "state \(TranscriptionState.transcribing)",
            "last hello world",
            "state \(TranscriptionState.idle)", "error nil",
        ])
    }

    @Test func refusedStartPublishesTheDetailBeforeTheErrorState() async {
        await harness.transcriber.setModelLoaded(false)
        await harness.coordinator.startRecordingIfIdle()

        #expect(recorder.events == [
            "error Model not loaded yet. Please wait...",
            "state \(TranscriptionState.error("Model not loaded"))",
        ])
    }

    @Test func shortRecordingPublishesIdleBeforeTheDetail() async {
        await harness.recorder.record(seconds: 0.4)
        await harness.coordinator.startRecordingIfIdle()
        await harness.coordinator.stopRecordingAndTranscribe()

        #expect(recorder.events == [
            "state \(TranscriptionState.recording)", "error nil",
            "state \(TranscriptionState.idle)", "error Recording too short",
        ])
    }

    @Test func cancelPublishesIdleBeforeClearingTheError() async {
        await harness.coordinator.startRecordingIfIdle()
        await harness.coordinator.cancel()

        #expect(recorder.events == [
            "state \(TranscriptionState.recording)", "error nil",
            "state \(TranscriptionState.idle)", "error nil",
        ])
    }

    @Test func failedTranscriptionPublishesTheDetailBeforeTheErrorState() async {
        await harness.transcriber.fail(with: FakeError(message: "Decoder crashed"))
        await harness.coordinator.startRecordingIfIdle()
        await harness.coordinator.stopRecordingAndTranscribe()

        #expect(recorder.events == [
            "state \(TranscriptionState.recording)", "error nil",
            "state \(TranscriptionState.transcribing)",
            "error Decoder crashed",
            "state \(TranscriptionState.error("Decoder crashed"))",
        ])
    }
}
