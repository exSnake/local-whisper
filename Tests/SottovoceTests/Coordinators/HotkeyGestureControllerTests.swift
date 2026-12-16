import Foundation
import Testing
@testable import Sottovoce

@MainActor
struct HotkeyGestureControllerTests {
    private let harness = DictationHarness()
    private let clock = ManualClock()
    private let controller: HotkeyGestureController

    init() {
        let clock = self.clock
        controller = HotkeyGestureController(appState: harness.appState, now: { clock.now })
        controller.start()
    }

    @Test func holdRecordsUntilReleaseThenTranscribes() async {
        press(at: 0)
        #expect(await harness.eventually { harness.state == .recording })

        release(at: 1.5)
        #expect(await harness.eventually { await harness.injector.injections.count == 1 })
        #expect(harness.state == .idle)
        #expect(await harness.calls() == ["mute", "start", "stop", "restore", "transcribe", "inject"])
    }

    @Test func releaseBeforeTheStartFinishesStillTranscribes() async {
        let gate = Gate()
        await harness.recorder.holdStart(at: gate)
        press(at: 0)
        await gate.waitForArrival()

        release(at: 1.5)
        await gate.open()

        #expect(await harness.eventually { await harness.injector.injections.count == 1 })
        #expect(harness.state == .idle)
    }

    @Test func singleTapCancelsOnceTheDoubleTapWindowPasses() async {
        press(at: 0)
        release(at: 0.1)
        #expect(await harness.eventually { harness.state == .recording })
        clock.now = 1.0

        #expect(await harness.eventually { harness.state == .idle })
        #expect(await harness.eventually { await harness.calls() == ["mute", "start", "stop", "restore"] })
    }

    @Test func doubleTapKeepsRecordingUntilTheNextPress() async {
        await latch()
        clock.now = 2
        try? await Task.sleep(for: .milliseconds(600))
        #expect(harness.state == .recording)
        #expect(await harness.calls() == ["mute", "start"])

        press(at: 5)
        #expect(await harness.eventually { await harness.injector.injections.count == 1 })
        release(at: 5.1)
        #expect(harness.state == .idle)
    }

    @Test func modifierOnlyStopWaitsForTheRelease() async {
        await latch()

        press(at: 5, modifierOnly: true)
        try? await Task.sleep(for: .milliseconds(50))
        #expect(harness.state == .recording)

        release(at: 5.1)
        #expect(await harness.eventually { await harness.injector.injections.count == 1 })
    }

    @Test func modifierOnlyStopIsCancelledByAnotherShortcut() async {
        await latch()

        press(at: 5, modifierOnly: true)
        controller.hotkeyInterrupted()

        #expect(await harness.eventually { harness.state == .idle })
        #expect(await harness.eventually { await harness.calls() == ["mute", "start", "stop", "restore"] })
    }

    @Test func interruptedHoldCancels() async {
        press(at: 0, modifierOnly: true)
        #expect(await harness.eventually { harness.state == .recording })

        controller.hotkeyInterrupted()
        #expect(await harness.eventually { harness.state == .idle })
        #expect(await harness.transcriber.requests.isEmpty)
    }

    @Test func pressIsIgnoredWhileTranscribing() async {
        let gate = Gate()
        await harness.transcriber.hold(at: gate)
        press(at: 0)
        #expect(await harness.eventually { harness.state == .recording })
        release(at: 2)
        await gate.waitForArrival()

        press(at: 3)
        release(at: 4)
        await gate.open()

        #expect(await harness.eventually { harness.state == .idle })
        try? await Task.sleep(for: .milliseconds(50))
        #expect(await harness.calls() == ["mute", "start", "stop", "restore", "transcribe", "inject"])
    }

    @Test func recordingStartedElsewhereStopsOnTheNextPress() async {
        await harness.coordinator.startRecordingIfIdle()
        await Task.yield()

        press(at: 10)
        #expect(await harness.eventually { await harness.injector.injections.count == 1 })
    }

    @Test func recordingCancelledElsewhereIsForgotten() async {
        await latch()
        await harness.coordinator.cancel()
        await settle()

        press(at: 10)
        #expect(await harness.eventually { harness.state == .recording })
        #expect(await harness.calls() == ["mute", "start", "stop", "restore", "mute", "start"])
    }

    @Test func doubleTapWhoseStartFailedIsForgotten() async {
        await harness.transcriber.setModelLoaded(false)
        press(at: 0)
        release(at: 0.1)
        press(at: 0.2)
        release(at: 0.3)
        #expect(await harness.eventually { harness.state == .error("Model not loaded") })
        await Task.yield()

        await harness.transcriber.setModelLoaded(true)
        press(at: 10)
        #expect(await harness.eventually { harness.state == .recording })
    }

    private func press(at time: TimeInterval, modifierOnly: Bool = false) {
        clock.now = time
        controller.hotkeyPressed(modifierOnly: modifierOnly)
    }

    private func release(at time: TimeInterval) {
        clock.now = time
        controller.hotkeyReleased()
    }

    /// Double-tap, then wait until the recording runs and its start has finished.
    private func latch() async {
        press(at: 0)
        release(at: 0.1)
        press(at: 0.2)
        release(at: 0.3)
        #expect(await harness.eventually { harness.state == .recording })
        await settle()
    }

    /// Lets work already handed to the coordinator run to its end.
    private func settle() async {
        try? await Task.sleep(for: .milliseconds(100))
    }
}
