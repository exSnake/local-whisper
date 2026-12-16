import Carbon.HIToolbox
import Foundation
import Testing
@testable import Sottovoce

@Suite(.timeLimit(.minutes(1)))
@MainActor
struct HotkeyGestureControllerTests {
    private let harness = DictationHarness()
    private let clock = ManualClock()
    private let controller: HotkeyGestureController

    init() {
        let clock = self.clock
        controller = HotkeyGestureController(session: harness.session, commands: harness.coordinator, now: { clock.now })
        controller.start()
    }

    @Test func holdRecordsUntilReleaseThenTranscribes() async {
        press(at: 0)
        #expect(await harness.eventually { await harness.calls() == ["mute", "start"] })
        #expect(harness.state == .recording)

        release(at: 1.5)
        #expect(await finishedDictating())
        #expect(await harness.calls() == ["mute", "start", "stop", "restore", "transcribe", "inject"])
    }

    @Test func releaseBeforeTheStartFinishesStillTranscribes() async {
        let gate = Gate()
        await harness.recorder.holdStart(at: gate)
        press(at: 0)
        #expect(await gate.waitForArrival())

        release(at: 1.5)
        await gate.open()

        #expect(await finishedDictating())
    }

    @Test func singleTapCancelsOnceTheDoubleTapWindowPasses() async {
        press(at: 0)
        release(at: 0.1)
        #expect(await harness.eventually { await harness.calls() == ["mute", "start"] })
        clock.now = 1.0

        #expect(await harness.eventually { await harness.calls() == ["mute", "start", "stop", "restore"] })
        #expect(harness.state == .idle)
    }

    @Test func lateSecondPressBeforeTheTimerFiresCancelsThenStartsAgain() async {
        press(at: 0)
        release(at: 0.1)
        #expect(await harness.eventually { await harness.calls() == ["mute", "start"] })

        press(at: 1.0)

        #expect(await harness.eventually { await harness.calls() == ["mute", "start", "stop", "restore", "mute", "start"] })
        #expect(harness.state == .recording)
    }

    @Test func tapWindowEndingWhileTheStartIsHeldCancelsOnceStarted() async {
        let gate = Gate()
        await harness.recorder.holdStart(at: gate)
        press(at: 0)
        release(at: 0.1)
        #expect(await gate.waitForArrival())
        clock.now = 1.0
        try? await Task.sleep(for: .milliseconds(600))

        await gate.open()

        #expect(await harness.eventually { await harness.calls() == ["mute", "start", "stop", "restore"] })
        #expect(harness.state == .idle)
        #expect(await harness.transcriber.requests.isEmpty)
    }

    @Test func doubleTapIsStillRecordingAfterTheTapWindowWouldHaveEnded() async {
        await latch()
        clock.now = 2
        try? await Task.sleep(for: .milliseconds(600))
        #expect(harness.state == .recording)
        #expect(await harness.calls() == ["mute", "start"])

        press(at: 5)
        #expect(await finishedDictating())
        release(at: 5.1)
        #expect(harness.state == .idle)
    }

    @Test func modifierOnlyPressWhileLatchedDoesNotStopUntilItsRelease() async {
        await latch()

        press(at: 5, modifierOnly: true)
        try? await Task.sleep(for: .milliseconds(50))
        #expect(harness.state == .recording)
        #expect(await harness.calls() == ["mute", "start"])

        release(at: 5.1)
        #expect(await finishedDictating())
    }

    @Test func modifierOnlyStopIsCancelledByAnotherShortcut() async {
        await latch()

        press(at: 5, modifierOnly: true)
        controller.hotkeyInterrupted()

        #expect(await harness.eventually { await harness.calls() == ["mute", "start", "stop", "restore"] })
        #expect(harness.state == .idle)
    }

    @Test func interruptedHoldCancels() async {
        let scheduled = virtualTimeController()
        scheduled.controller.hotkeyPressed(modifierOnly: true)
        clock.now = HotkeyGesture.chordHoldThreshold
        scheduled.scheduler.runPending()
        #expect(await harness.eventually { await harness.calls() == ["mute", "start"] })
        let controller = scheduled.controller

        controller.hotkeyInterrupted()
        #expect(await harness.eventually { await harness.calls() == ["mute", "start", "stop", "restore"] })
        #expect(harness.state == .idle)
        #expect(await harness.transcriber.requests.isEmpty)
    }

    @Test func chordInterruptedBeforeItsThresholdNeverMutesOrRecords() async {
        let scheduled = virtualTimeController()
        scheduled.controller.hotkeyPressed(modifierOnly: true)
        scheduled.controller.hotkeyInterrupted()
        clock.now = 1
        scheduled.scheduler.runPending()
        await mainQueueDrained()

        #expect(await harness.calls().isEmpty)
        #expect(harness.state == .idle)
        #expect(!scheduled.scheduler.hasPendingWork)
    }

    @Test func keyJoiningASecondChordPressNeverMutesOrRecords() async {
        let scheduled = virtualTimeController()
        clock.now = 0.07
        scheduled.controller.hotkeyPressed(modifierOnly: true)
        clock.now = 0.13
        scheduled.controller.hotkeyReleased()
        clock.now = 0.16
        scheduled.controller.hotkeyPressed(modifierOnly: true)
        clock.now = 0.22
        scheduled.controller.hotkeyInterrupted()
        clock.now = 5
        scheduled.scheduler.runPending()
        await mainQueueDrained()

        #expect(await harness.calls().isEmpty)
        #expect(harness.state == .idle)
        #expect(!scheduled.scheduler.hasPendingWork)
    }

    @Test func chordDoubleTapStartsOnTheSecondRelease() async {
        let scheduled = virtualTimeController()
        scheduled.controller.hotkeyPressed(modifierOnly: true)
        clock.now = 0.1
        scheduled.controller.hotkeyReleased()
        clock.now = 0.2
        scheduled.controller.hotkeyPressed(modifierOnly: true)
        await mainQueueDrained()
        #expect(await harness.calls().isEmpty)

        clock.now = 0.3
        scheduled.controller.hotkeyReleased()
        #expect(await harness.eventually { await harness.calls() == ["mute", "start"] })
        clock.now = 5
        scheduled.scheduler.runPending()
        #expect(harness.state == .recording)
        #expect(!scheduled.scheduler.hasPendingWork)
    }

    @Test func pressIsIgnoredWhileTranscribing() async {
        let gate = Gate()
        await harness.transcriber.hold(at: gate)
        press(at: 0)
        #expect(await harness.eventually { await harness.calls() == ["mute", "start"] })
        release(at: 2)
        #expect(await gate.waitForArrival())

        press(at: 3)
        release(at: 4)
        await gate.open()

        #expect(await finishedDictating())
        #expect(await harness.calls() == ["mute", "start", "stop", "restore", "transcribe", "inject"])
    }

    @Test func recordingStartedElsewhereStopsOnTheNextPress() async {
        await harness.coordinator.startRecordingIfIdle()

        press(at: 10)
        #expect(await finishedDictating())
    }

    @Test func recordingCancelledElsewhereIsForgotten() async {
        await latch()
        await harness.coordinator.cancel()
        #expect(await harness.calls() == ["mute", "start", "stop", "restore"])
        #expect(harness.state == .idle)

        press(at: 10)
        #expect(await harness.eventually { await harness.calls() == ["mute", "start", "stop", "restore", "mute", "start"] })
        #expect(harness.state == .recording)
    }

    @Test func doubleTapWhoseStartFailedIsForgotten() async {
        await harness.transcriber.setModelLoaded(false)
        press(at: 0)
        release(at: 0.1)
        press(at: 0.2)
        release(at: 0.3)
        #expect(await harness.eventually { harness.state == .error("Model not loaded") })

        await harness.transcriber.setModelLoaded(true)
        press(at: 10)
        #expect(await harness.eventually { await harness.calls() == ["mute", "start"] })
        #expect(harness.state == .recording)
    }

    @Test func shiftJoiningAGlobeHoldOnTheTapAloneCancelsWithoutLatching() async {
        let manager = globeManagerDrivingTheController()
        let fn = CGEventFlags.maskSecondaryFn
        let presses: [(time: TimeInterval, keyCode: Int, flags: CGEventFlags)] = [
            (0, kVK_Function, fn),
            (0.07, kVK_Shift, [.maskShift, .maskSecondaryFn]),
            (0.14, kVK_Shift, fn),
            (0.21, kVK_Function, []),
        ]
        for press in presses {
            clock.now = press.time
            _ = manager.handleEvent(KeyEvents.flagsChanged(press.keyCode, press.flags))
            await mainQueueDrained()
        }
        clock.now = 1.0

        #expect(await harness.eventually { await harness.calls() == ["mute", "start", "stop", "restore"] })
        #expect(harness.state == .idle)
        #expect(await harness.transcriber.requests.isEmpty)
    }

    /// A manager following the bare Globe key with no tap or monitor installed, wired to the controller
    /// as the app wires it.
    private func globeManagerDrivingTheController() -> HotkeyManager {
        let store = IsolatedDefaults()
        ShortcutStore(defaults: store.defaults).save(Shortcut(keyCode: UInt16(kVK_Function), modifiers: []))
        let manager = HotkeyManager(store: ShortcutStore(defaults: store.defaults))
        manager.loadSavedHotkey()
        let controller = self.controller
        manager.onKeyDown = { controller.hotkeyPressed(modifierOnly: false) }
        manager.onKeyUp = { controller.hotkeyReleased() }
        manager.onCancel = { controller.hotkeyInterrupted() }
        return manager
    }

    /// Returns once the callbacks already queued on the main queue have run.
    private func mainQueueDrained() async {
        await withCheckedContinuation { continuation in
            DispatchQueue.main.async { continuation.resume() }
        }
    }

    /// A second controller on the same session whose timers run only through the returned scheduler.
    private func virtualTimeController() -> (controller: HotkeyGestureController, scheduler: ManualScheduler) {
        let clock = self.clock
        let scheduler = ManualScheduler()
        let controller = HotkeyGestureController(
            session: harness.session,
            commands: harness.coordinator,
            now: { clock.now },
            schedule: { scheduler.schedule(after: $0, $1) }
        )
        controller.start()
        return (controller, scheduler)
    }

    private func press(at time: TimeInterval, modifierOnly: Bool = false) {
        clock.now = time
        controller.hotkeyPressed(modifierOnly: modifierOnly)
    }

    private func release(at time: TimeInterval) {
        clock.now = time
        controller.hotkeyReleased()
    }

    /// Double-tap, then wait until the recording has started.
    private func latch() async {
        press(at: 0)
        release(at: 0.1)
        press(at: 0.2)
        release(at: 0.3)
        #expect(await harness.eventually { await harness.calls() == ["mute", "start"] })
        #expect(harness.state == .recording)
    }

    /// Whether one dictation got typed and the coordinator is back to idle.
    private func finishedDictating() async -> Bool {
        await harness.eventually { await harness.injector.injections.count == 1 && harness.state == .idle }
    }
}
