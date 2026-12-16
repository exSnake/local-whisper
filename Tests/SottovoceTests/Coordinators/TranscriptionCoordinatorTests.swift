import Foundation
import Testing
@testable import Sottovoce

@Suite(.timeLimit(.minutes(1)))
@MainActor
struct TranscriptionCoordinatorTests {
    private let harness = DictationHarness()

    // MARK: Start

    @Test func startMutesTheSpeakersThenRecords() async {
        await harness.coordinator.startRecordingIfIdle()

        #expect(harness.state == .recording)
        #expect(harness.appState.errorMessage == nil)
        #expect(await harness.calls() == ["mute", "start"])
    }

    @Test func recordingStateIsPublishedBeforeTheSpeakersAreMuted() async {
        let harness = self.harness
        let observed = StateSamples()
        await harness.muter.whenMuting { observed.append(harness.state) }

        await harness.coordinator.startRecordingIfIdle()

        #expect(observed.values == [.recording])
    }

    @Test func startWithoutMutingWhenTheSettingIsOff() async {
        harness.appState.muteAudioWhileRecording = false
        await harness.coordinator.startRecordingIfIdle()
        await harness.coordinator.stopRecordingAndTranscribe()

        #expect(await harness.calls() == ["start", "stop", "transcribe", "inject"])
    }

    @Test func startIsIgnoredWhileRecording() async {
        await harness.coordinator.startRecordingIfIdle()
        await harness.coordinator.startRecordingIfIdle()

        #expect(await harness.calls() == ["mute", "start"])
    }

    @Test func startIsRefusedUntilTheModelIsLoaded() async {
        await harness.transcriber.setModelLoaded(false)
        await harness.coordinator.startRecordingIfIdle()

        #expect(harness.state == .error("Model not loaded"))
        #expect(harness.appState.errorMessage == "Model not loaded yet. Please wait...")
        #expect(await harness.calls() == [])
    }

    @Test func startIsRefusedWithoutBothPermissions() async {
        harness.appState.permissionsService.accessibilityGranted = false
        await harness.coordinator.startRecordingIfIdle()

        #expect(harness.state == .error("Permissions needed"))
        #expect(harness.appState.errorMessage == "Please grant microphone and accessibility permissions")
        #expect(await harness.calls() == [])
    }

    @Test func failedStartRestoresTheSpeakersAndShowsTheError() async {
        await harness.recorder.failStart(with: FakeError(message: "No input device"))
        await harness.coordinator.startRecordingIfIdle()

        #expect(harness.state == .error("No input device"))
        #expect(harness.appState.errorMessage == "No input device")
        #expect(await harness.calls() == ["mute", "start", "restore"])
    }

    @Test func failedMuteDoesNotStopTheRecording() async {
        await harness.muter.failMute(with: FakeError(message: "No output device"))
        await harness.coordinator.startRecordingIfIdle()

        #expect(harness.state == .recording)
        #expect(await harness.calls() == ["mute", "start"])
    }

    @Test func startIsAllowedFromAnErrorState() async {
        await harness.transcriber.setModelLoaded(false)
        await harness.coordinator.startRecordingIfIdle()
        await harness.transcriber.setModelLoaded(true)
        await harness.coordinator.startRecordingIfIdle()

        #expect(harness.state == .recording)
        #expect(harness.appState.errorMessage == nil)
    }

    // MARK: Stop and transcribe

    @Test func stopTranscribesThenTypesTheText() async {
        await harness.coordinator.startRecordingIfIdle()
        await harness.coordinator.stopRecordingAndTranscribe()

        #expect(await harness.calls() == ["mute", "start", "stop", "restore", "transcribe", "inject"])
        #expect(harness.state == .idle)
        #expect(harness.appState.errorMessage == nil)
        #expect(harness.appState.lastTranscription == "hello world")
        #expect(await harness.injector.injections == [
            .init(text: "hello world", useClipboardFallback: true, useSimulateKeypresses: false)
        ])
    }

    @Test func transcriptionGetsTheRecordingLanguageAndVocabulary() async {
        harness.appState.language = "it"
        harness.appState.customVocabulary = ["Sottovoce", "WhisperKit"]
        await harness.recorder.record(seconds: 3)

        await dictate()

        #expect(await harness.transcriber.requests == [.init(seconds: 3, language: "it", prompt: "Sottovoce, WhisperKit")])
    }

    @Test func autoDetectPassesAnEmptyLanguageAndNoPrompt() async {
        harness.appState.language = ""
        await dictate()

        #expect(await harness.transcriber.requests == [.init(seconds: 2, language: "", prompt: nil)])
    }

    @Test func injectionFollowsTheTypingSettings() async {
        harness.appState.useSimulateKeypresses = true
        harness.appState.useClipboardFallback = false
        await dictate()

        #expect(await harness.injector.injections == [
            .init(text: "hello world", useClipboardFallback: false, useSimulateKeypresses: true)
        ])
    }

    @Test func emptyTranscriptionTypesNothingAndReplacesTheLastResult() async {
        harness.appState.lastTranscription = "previous result"
        await harness.transcriber.respond(with: "")
        await dictate()

        #expect(await harness.calls() == ["mute", "start", "stop", "restore", "transcribe"])
        #expect(harness.state == .idle)
        #expect(harness.appState.lastTranscription == "")
    }

    @Test func recordingShorterThanHalfASecondIsDropped() async {
        await harness.recorder.record(seconds: 0.4)
        await dictate()

        #expect(harness.state == .idle)
        #expect(harness.appState.errorMessage == "Recording too short")
        #expect(await harness.calls() == ["mute", "start", "stop", "restore"])
    }

    @Test func recordingOfExactlyHalfASecondIsTranscribed() async {
        await harness.recorder.record(seconds: 0.5)
        await dictate()

        #expect(await harness.transcriber.requests.map(\.seconds) == [0.5])
        #expect(await harness.injector.injections.map(\.text) == ["hello world"])
        #expect(harness.state == .idle)
    }

    @Test func failedTranscriptionShowsTheError() async {
        await harness.transcriber.fail(with: FakeError(message: "Decoder crashed"))
        await dictate()

        #expect(harness.state == .error("Decoder crashed"))
        #expect(harness.appState.errorMessage == "Decoder crashed")
        #expect(await harness.injector.injections.isEmpty)
    }

    @Test func failedInjectionShowsTheErrorAndKeepsTheText() async {
        await harness.injector.fail(with: FakeError(message: "Paste failed"))
        await dictate()

        #expect(harness.state == .error("Paste failed"))
        #expect(harness.appState.lastTranscription == "hello world")
    }

    @Test func stopIsIgnoredWhenNotRecording() async {
        await harness.coordinator.stopRecordingAndTranscribe()
        #expect(await harness.calls() == [])
        #expect(harness.state == .idle)
    }

    @Test func errorIsStillShownAfterTwoAndAHalfSecondsThenClearsItself() async {
        await harness.transcriber.setModelLoaded(false)
        await harness.coordinator.startRecordingIfIdle()
        #expect(harness.state == .error("Model not loaded"))

        try? await Task.sleep(for: .seconds(2.5))
        #expect(harness.state == .error("Model not loaded"))
        #expect(await harness.eventually(timeout: 2) { harness.state == .idle })
        #expect(harness.appState.errorMessage == "Model not loaded yet. Please wait...")
    }

    // MARK: Toggle

    @Test func toggleStartsThenStopsAndTranscribes() async {
        await harness.coordinator.toggleRecording()
        #expect(harness.state == .recording)
        await harness.coordinator.toggleRecording()
        #expect(harness.state == .idle)
        #expect(await harness.calls() == ["mute", "start", "stop", "restore", "transcribe", "inject"])
    }

    @Test func toggleAndStartAreIgnoredWhileTranscribing() async {
        let gate = Gate()
        await harness.transcriber.hold(at: gate)
        await harness.coordinator.startRecordingIfIdle()
        let stop = Task { await harness.coordinator.stopRecordingAndTranscribe() }
        #expect(await gate.waitForArrival())
        #expect(harness.state == .transcribing)

        await harness.coordinator.toggleRecording()
        await harness.coordinator.startRecordingIfIdle()
        await gate.open()
        await stop.value

        #expect(await harness.calls() == ["mute", "start", "stop", "restore", "transcribe", "inject"])
    }

    // MARK: Cancel

    @Test func cancelWhileRecordingDiscardsTheAudio() async {
        await harness.coordinator.startRecordingIfIdle()
        await harness.coordinator.cancel()

        #expect(harness.state == .idle)
        #expect(harness.appState.errorMessage == nil)
        #expect(await harness.calls() == ["mute", "start", "stop", "restore"])
    }

    @Test func cancelWhileTranscribingDropsTheResult() async {
        let gate = Gate()
        await harness.transcriber.hold(at: gate)
        await harness.coordinator.startRecordingIfIdle()
        let stop = Task { await harness.coordinator.stopRecordingAndTranscribe() }
        #expect(await gate.waitForArrival())

        await harness.coordinator.cancel()
        #expect(harness.state == .idle)
        await gate.open()
        await stop.value

        #expect(harness.state == .idle)
        #expect(harness.appState.lastTranscription == "")
        #expect(await harness.injector.injections.isEmpty)
    }

    @Test func cancelWhenIdleDoesNothing() async {
        await harness.coordinator.cancel()
        #expect(harness.state == .idle)
        #expect(await harness.calls() == [])
    }

    @Test func cancelLeavesAnErrorStateAlone() async {
        await harness.transcriber.setModelLoaded(false)
        await harness.coordinator.startRecordingIfIdle()
        await harness.coordinator.cancel()
        #expect(harness.state == .error("Model not loaded"))
    }

    // MARK: Requests while a recording is starting

    @Test func stopRequestedWhileStartingRunsOnceStarted() async {
        let gate = Gate()
        await harness.recorder.holdStart(at: gate)
        let start = Task { await harness.coordinator.startRecordingIfIdle() }
        #expect(await gate.waitForArrival())

        await harness.coordinator.stopRecordingAndTranscribe()
        #expect(harness.state == .recording)
        await gate.open()
        await start.value

        #expect(harness.state == .idle)
        #expect(await harness.calls() == ["mute", "start", "stop", "restore", "transcribe", "inject"])
    }

    @Test func cancelRequestedWhileStartingRunsOnceStarted() async {
        let gate = Gate()
        await harness.recorder.holdStart(at: gate)
        let start = Task { await harness.coordinator.startRecordingIfIdle() }
        #expect(await gate.waitForArrival())

        await harness.coordinator.cancel()
        await gate.open()
        await start.value

        #expect(harness.state == .idle)
        #expect(await harness.calls() == ["mute", "start", "stop", "restore"])
    }

    @Test func cancelWhileStartingWinsOverALaterStop() async {
        let gate = Gate()
        await harness.recorder.holdStart(at: gate)
        let start = Task { await harness.coordinator.startRecordingIfIdle() }
        #expect(await gate.waitForArrival())

        await harness.coordinator.cancel()
        await harness.coordinator.stopRecordingAndTranscribe()
        await gate.open()
        await start.value

        #expect(await harness.calls() == ["mute", "start", "stop", "restore"])
    }

    @Test func cancelWhileStartingWinsOverAnEarlierStop() async {
        let gate = Gate()
        await harness.recorder.holdStart(at: gate)
        let start = Task { await harness.coordinator.startRecordingIfIdle() }
        #expect(await gate.waitForArrival())

        await harness.coordinator.stopRecordingAndTranscribe()
        await harness.coordinator.cancel()
        await gate.open()
        await start.value

        #expect(await harness.calls() == ["mute", "start", "stop", "restore"])
    }

    @Test func secondStartWhileStartingIsIgnored() async {
        let gate = Gate()
        await harness.recorder.holdStart(at: gate)
        let start = Task { await harness.coordinator.startRecordingIfIdle() }
        #expect(await gate.waitForArrival())

        await harness.coordinator.startRecordingIfIdle()
        await gate.open()
        await start.value

        #expect(await harness.calls() == ["mute", "start"])
    }

    @Test func requestWhileAStartFailsIsDropped() async {
        let gate = Gate()
        await harness.recorder.holdStart(at: gate)
        await harness.recorder.failStart(with: FakeError(message: "No input device"))
        let start = Task { await harness.coordinator.startRecordingIfIdle() }
        #expect(await gate.waitForArrival())

        await harness.coordinator.stopRecordingAndTranscribe()
        await gate.open()
        await start.value

        #expect(harness.state == .error("No input device"))
        #expect(await harness.calls() == ["mute", "start", "restore"])
    }

    // MARK: Stale work

    @Test(arguments: [true, false])
    func cancelledTranscriptionFinishingLateLeavesTheNextRecordingAlone(succeeds: Bool) async {
        let gate = Gate()
        await harness.transcriber.hold(at: gate)
        if !succeeds {
            await harness.transcriber.fail(with: FakeError(message: "Decoder crashed"))
        }
        await harness.coordinator.startRecordingIfIdle()
        let first = Task { await harness.coordinator.stopRecordingAndTranscribe() }
        #expect(await gate.waitForArrival())
        await harness.coordinator.cancel()
        await harness.coordinator.startRecordingIfIdle()
        #expect(harness.state == .recording)

        await gate.open()
        await first.value

        #expect(harness.state == .recording)
        #expect(harness.appState.errorMessage == nil)
        #expect(harness.appState.lastTranscription == "")
        #expect(await harness.injector.injections.isEmpty)
    }

    @Test func cancelWhileStoppingRestoresOnceAndTranscribesNothing() async {
        let gate = Gate()
        await harness.recorder.holdStop(at: gate)
        await harness.coordinator.startRecordingIfIdle()
        let stop = Task { await harness.coordinator.stopRecordingAndTranscribe() }
        #expect(await gate.waitForArrival())

        await harness.coordinator.cancel()
        #expect(harness.state == .idle)
        await gate.open()
        await stop.value

        #expect(harness.state == .idle)
        #expect(await harness.calls() == ["mute", "start", "stop", "restore"])
    }

    @Test func secondStopWhileStoppingIsIgnored() async {
        let gate = Gate()
        await harness.recorder.holdStop(at: gate)
        await harness.coordinator.startRecordingIfIdle()
        let stop = Task { await harness.coordinator.stopRecordingAndTranscribe() }
        #expect(await gate.waitForArrival())

        await harness.coordinator.stopRecordingAndTranscribe()
        await gate.open()
        await stop.value

        #expect(await harness.calls() == ["mute", "start", "stop", "restore", "transcribe", "inject"])
    }

    @Test func settingsAreReadWhenEachServiceIsCalled() async {
        let gate = Gate()
        await harness.transcriber.hold(at: gate)
        await harness.coordinator.startRecordingIfIdle()
        harness.appState.language = "it"
        let stop = Task { await harness.coordinator.stopRecordingAndTranscribe() }
        #expect(await gate.waitForArrival())

        harness.appState.language = "de"
        harness.appState.useSimulateKeypresses = true
        await gate.open()
        await stop.value

        #expect(await harness.transcriber.requests.map(\.language) == ["it"])
        #expect(await harness.injector.injections.map(\.useSimulateKeypresses) == [true])
    }

    // MARK: Refused starts

    @Test(arguments: [(false, true), (true, false), (false, false)])
    func startIsRefusedUnlessBothPermissionsAreGranted(microphone: Bool, accessibility: Bool) async {
        harness.appState.permissionsService.microphoneGranted = microphone
        harness.appState.permissionsService.accessibilityGranted = accessibility
        await harness.coordinator.startRecordingIfIdle()

        #expect(harness.state == .error("Permissions needed"))
        #expect(await harness.calls() == [])
    }

    @Test func missingModelIsReportedBeforeMissingPermissions() async {
        harness.appState.permissionsService.microphoneGranted = false
        harness.appState.permissionsService.accessibilityGranted = false
        await harness.transcriber.setModelLoaded(false)
        await harness.coordinator.startRecordingIfIdle()

        #expect(harness.state == .error("Model not loaded"))
    }

    private func dictate() async {
        await harness.coordinator.startRecordingIfIdle()
        await harness.coordinator.stopRecordingAndTranscribe()
    }
}
