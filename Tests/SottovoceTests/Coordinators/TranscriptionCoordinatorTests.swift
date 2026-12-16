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
        #expect(harness.session.errorMessage == nil)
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
        harness.preferences.muteAudioWhileRecording = false
        await harness.coordinator.startRecordingIfIdle()
        await harness.coordinator.stopRecordingAndTranscribe()

        #expect(await harness.calls() == ["start", "stop", "restore", "transcribe", "inject"])
    }

    @Test func stopRestoresTheSpeakersWhenTheSettingIsTurnedOffWhileRecording() async {
        await harness.coordinator.startRecordingIfIdle()
        harness.preferences.muteAudioWhileRecording = false
        await harness.coordinator.stopRecordingAndTranscribe()

        #expect(await harness.calls() == ["mute", "start", "stop", "restore", "transcribe", "inject"])
    }

    @Test func quittingWhileRecordingRestoresTheSpeakers() async {
        await harness.coordinator.startRecordingIfIdle()
        await harness.coordinator.restoreSystemAudio()

        #expect(await harness.calls() == ["mute", "start", "restore"])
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
        #expect(harness.session.errorMessage == "Model not loaded yet. Please wait...")
        #expect(await harness.calls() == [])
    }

    @Test func startIsRefusedWithoutBothPermissions() async {
        harness.permissionsService.accessibilityGranted = false
        await harness.coordinator.startRecordingIfIdle()

        #expect(harness.state == .error("Permissions needed"))
        #expect(harness.session.errorMessage == "Please grant the Microphone and Accessibility permissions")
        #expect(await harness.calls() == [])
    }

    @Test func aRefusedStartNamesThePermissionAsSystemSettingsDoes() async {
        let harness = DictationHarness(accessibilityName: .deviceControlAndDataAccess)
        harness.permissionsService.accessibilityGranted = false
        await harness.coordinator.startRecordingIfIdle()

        #expect(harness.session.errorMessage == "Please grant the Microphone and Device Control and Data Access permissions")
    }

    @Test func failedStartRestoresTheSpeakersAndShowsTheError() async {
        await harness.recorder.failStart(with: FakeError(message: "No input device"))
        await harness.coordinator.startRecordingIfIdle()

        #expect(harness.state == .error("No input device"))
        #expect(harness.session.errorMessage == "No input device")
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
        #expect(harness.session.errorMessage == nil)
    }

    // MARK: Stop and transcribe

    @Test func stopTranscribesThenTypesTheText() async {
        await harness.coordinator.startRecordingIfIdle()
        await harness.coordinator.stopRecordingAndTranscribe()

        #expect(await harness.calls() == ["mute", "start", "stop", "restore", "transcribe", "inject"])
        #expect(harness.state == .idle)
        #expect(harness.session.errorMessage == nil)
        #expect(harness.session.lastTranscription == "hello world")
        #expect(await harness.injector.injections == [
            .init(text: "hello world", useSimulateKeypresses: false)
        ])
    }

    @Test func transcriptionGetsTheRecordingLanguageAndVocabulary() async {
        harness.preferences.language = "it"
        harness.preferences.vocabulary = Vocabulary(terms: ["Sottovoce", "WhisperKit"])
        await harness.recorder.record(seconds: 3)

        await dictate()

        #expect(await harness.transcriber.requests == [.init(seconds: 3, language: "it", prompt: "Sottovoce, WhisperKit")])
    }

    @Test func autoDetectPassesAnEmptyLanguageAndNoPrompt() async {
        harness.preferences.language = ""
        await dictate()

        #expect(await harness.transcriber.requests == [.init(seconds: 2, language: "", prompt: nil)])
    }

    @Test func injectionFollowsTheTypingSettings() async {
        harness.preferences.useSimulateKeypresses = true
        await dictate()

        #expect(await harness.injector.injections == [
            .init(text: "hello world", useSimulateKeypresses: true)
        ])
    }

    @Test func emptyTranscriptionTypesNothingAndReplacesTheLastResult() async {
        harness.session.lastTranscription = "previous result"
        await harness.transcriber.respond(with: "")
        await dictate()

        #expect(await harness.calls() == ["mute", "start", "stop", "restore", "transcribe"])
        #expect(harness.state == .idle)
        #expect(harness.session.lastTranscription == "")
    }

    @Test func recordingShorterThanHalfASecondIsDroppedWithATimedError() async {
        await harness.recorder.record(seconds: 0.4)
        await dictate()

        #expect(harness.state == .error("Too short to transcribe"))
        #expect(harness.session.errorMessage == "Too short to transcribe")
        #expect(await harness.calls() == ["mute", "start", "stop", "restore"])
        #expect(await harness.eventually { harness.sleeper.deadlines == [.seconds(3)] })
        harness.sleeper.advance(by: .seconds(3))
        #expect(await harness.eventually { harness.state == .idle })
        #expect(harness.session.errorMessage == "Too short to transcribe")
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
        #expect(harness.session.errorMessage == "Decoder crashed")
        #expect(await harness.injector.injections.isEmpty)
    }

    @Test func failedInjectionShowsTheErrorAndKeepsTheText() async {
        await harness.injector.fail(with: FakeError(message: "Paste failed"))
        await dictate()

        #expect(harness.state == .error("Paste failed"))
        #expect(harness.session.lastTranscription == "hello world")
    }

    @Test func failedDeliveryIsPublishedAndKeepsTheText() async {
        await harness.injector.fail(with: DeliveryFailure.clipboardChanged)
        await dictate()

        #expect(harness.session.deliveryFailure == .clipboardChanged)
        #expect(harness.session.errorMessage == DeliveryFailure.clipboardChanged.localizedDescription)
        #expect(harness.state == .error(DeliveryFailure.clipboardChanged.localizedDescription))
        #expect(harness.session.lastTranscription == "hello world")
    }

    @Test func nextRecordingClearsTheDeliveryFailure() async {
        await harness.injector.fail(with: DeliveryFailure.clipboardRefused)
        await dictate()

        await harness.coordinator.startRecordingIfIdle()

        #expect(harness.session.deliveryFailure == nil)
    }

    @Test func focusMovedAfterTheRecordingStoppedKeepsTheTextBack() async {
        let gate = Gate()
        await harness.transcriber.hold(at: gate)
        await harness.coordinator.startRecordingIfIdle()
        let stop = Task { await harness.coordinator.stopRecordingAndTranscribe() }
        #expect(await gate.waitForArrival())

        harness.destination.destination = .fixture(app: 200, element: 3)
        await gate.open()
        await stop.value

        #expect(harness.session.deliveryFailure == .destinationChanged)
        #expect(harness.state == .error(DeliveryFailure.destinationChanged.localizedDescription))
        #expect(harness.session.lastTranscription == "hello world")
        #expect(await harness.injector.injections.isEmpty)
    }

    @Test func destinationIsReadWhenTheRecordingStops() async {
        await harness.coordinator.startRecordingIfIdle()
        harness.destination.destination = .fixture(app: 200, element: 3)
        await harness.coordinator.stopRecordingAndTranscribe()

        #expect(harness.session.deliveryFailure == nil)
        #expect(await harness.injector.injections.map(\.text) == ["hello world"])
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
        #expect(await harness.eventually { harness.sleeper.deadlines == [.seconds(3)] })

        harness.sleeper.advance(by: .seconds(2.5))
        #expect(harness.state == .error("Model not loaded"))
        harness.sleeper.advance(by: .seconds(0.5))
        #expect(await harness.eventually { harness.state == .idle })
        #expect(harness.session.errorMessage == "Model not loaded yet. Please wait...")
    }

    @Test func retryCancelsTheOldErrorTimer() async {
        await harness.transcriber.setModelLoaded(false)
        await harness.coordinator.startRecordingIfIdle()
        #expect(await harness.eventually { harness.sleeper.deadlines == [.seconds(3)] })

        harness.sleeper.advance(by: .seconds(2))
        await harness.coordinator.startRecordingIfIdle()
        #expect(await harness.eventually { harness.sleeper.deadlines == [.seconds(5)] })

        harness.sleeper.advance(by: .seconds(1))
        #expect(harness.state == .error("Model not loaded"))
        harness.sleeper.advance(by: .seconds(2))
        #expect(await harness.eventually { harness.state == .idle })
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
        #expect(harness.session.errorMessage == nil)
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
        #expect(harness.session.lastTranscription == "")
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

    @Test func stopRequestedWhileStartingKeepsTheDestinationOfTheRequest() async {
        let gate = Gate()
        await harness.recorder.holdStart(at: gate)
        let start = Task { await harness.coordinator.startRecordingIfIdle() }
        #expect(await gate.waitForArrival())

        await harness.coordinator.stopRecordingAndTranscribe()
        harness.destination.destination = .fixture(app: 200, element: 3)
        await harness.coordinator.stopRecordingAndTranscribe()
        await gate.open()
        await start.value

        #expect(harness.session.deliveryFailure == .destinationChanged)
        #expect(harness.session.lastTranscription == "hello world")
        #expect(await harness.injector.injections.isEmpty)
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
        #expect(harness.session.errorMessage == nil)
        #expect(harness.session.lastTranscription == "")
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
        harness.preferences.language = "it"
        let stop = Task { await harness.coordinator.stopRecordingAndTranscribe() }
        #expect(await gate.waitForArrival())

        harness.preferences.language = "de"
        harness.preferences.useSimulateKeypresses = true
        await gate.open()
        await stop.value

        #expect(await harness.transcriber.requests.map(\.language) == ["it"])
        #expect(await harness.injector.injections.map(\.useSimulateKeypresses) == [true])
    }

    // MARK: Refused starts

    @Test(arguments: [(false, true), (true, false), (false, false)])
    func startIsRefusedUnlessBothPermissionsAreGranted(microphone: Bool, accessibility: Bool) async {
        harness.permissionsService.microphoneGranted = microphone
        harness.permissionsService.accessibilityGranted = accessibility
        await harness.coordinator.startRecordingIfIdle()

        #expect(harness.state == .error("Permissions needed"))
        #expect(await harness.calls() == [])
    }

    @Test func missingModelIsReportedBeforeMissingPermissions() async {
        harness.permissionsService.microphoneGranted = false
        harness.permissionsService.accessibilityGranted = false
        await harness.transcriber.setModelLoaded(false)
        await harness.coordinator.startRecordingIfIdle()

        #expect(harness.state == .error("Model not loaded"))
    }

    private func dictate() async {
        await harness.coordinator.startRecordingIfIdle()
        await harness.coordinator.stopRecordingAndTranscribe()
    }
}
