import Foundation
import Testing
@testable import Sottovoce

struct HotkeyGestureTests {
    // MARK: Hold to talk

    @Test func pressStartsRecordingAtOnce() {
        var gesture = HotkeyGesture()
        #expect(gesture.press(at: 0) == [.start])
        #expect(gesture.deadline == nil)
    }

    @Test func releaseAfterALongHoldStopsAndTranscribes() {
        var gesture = HotkeyGesture()
        _ = gesture.press(at: 0)
        #expect(gesture.release(at: 1.0) == .stopAndTranscribe)
        #expect(gesture.press(at: 2.0) == [.start])
    }

    @Test func releaseAtExactlyTheTapLimitIsStillATap() {
        var gesture = HotkeyGesture()
        _ = gesture.press(at: 0)
        #expect(gesture.release(at: HotkeyGesture.tapMaxDuration) == nil)
        #expect(gesture.deadline == HotkeyGesture.tapMaxDuration + HotkeyGesture.doubleTapWindow)
    }

    @Test func releaseJustAfterTheTapLimitIsAHold() {
        var gesture = HotkeyGesture()
        _ = gesture.press(at: 10)
        #expect(gesture.release(at: 10 + HotkeyGesture.tapMaxDuration + 0.01) == .stopAndTranscribe)
    }

    @Test func timingConstants() {
        #expect(HotkeyGesture.tapMaxDuration == 0.3)
        #expect(HotkeyGesture.doubleTapWindow == 0.4)
    }

    @Test func repeatedPressWhileHoldingDoesNothing() {
        var gesture = HotkeyGesture()
        _ = gesture.press(at: 0)
        #expect(gesture.press(at: 0.05) == [])
        #expect(gesture.release(at: 1.0) == .stopAndTranscribe)
    }

    @Test func releaseWithoutAPressDoesNothing() {
        var gesture = HotkeyGesture()
        #expect(gesture.release(at: 0) == nil)
        #expect(gesture.press(at: 1) == [.start])
    }

    // MARK: Single tap

    @Test func singleTapCancelsOnceTheWindowHasPassed() {
        var gesture = HotkeyGesture()
        _ = gesture.press(at: 0)
        _ = gesture.release(at: 0.1)
        #expect(gesture.deadline == 0.5)
        #expect(gesture.tick(at: 0.49) == nil)
        #expect(gesture.tick(at: 0.5) == .cancel)
        #expect(gesture.deadline == nil)
        #expect(gesture.tick(at: 1.0) == nil)
    }

    @Test func pressAfterAnExpiredTapCancelsThenStartsAgain() {
        var gesture = HotkeyGesture()
        _ = gesture.press(at: 0)
        _ = gesture.release(at: 0.1)
        #expect(gesture.press(at: 0.6) == [.cancel, .start])
        #expect(gesture.release(at: 2.0) == .stopAndTranscribe)
    }

    @Test func tickWithNothingPendingDoesNothing() {
        var gesture = HotkeyGesture()
        #expect(gesture.tick(at: 100) == nil)
        _ = gesture.press(at: 0)
        #expect(gesture.tick(at: 100) == nil)
        #expect(gesture.release(at: 100) == .stopAndTranscribe)
    }

    // MARK: Double tap hands-free

    @Test func doubleTapKeepsRecordingAfterRelease() {
        var gesture = HotkeyGesture()
        #expect(gesture.press(at: 0) == [.start])
        #expect(gesture.release(at: 0.1) == nil)
        #expect(gesture.press(at: 0.3) == [])
        #expect(gesture.deadline == nil)
        #expect(gesture.release(at: 0.35) == nil)
        #expect(gesture.tick(at: 60) == nil)
    }

    @Test func secondPressHeldLongStillLatches() {
        var gesture = HotkeyGesture()
        _ = gesture.press(at: 0)
        _ = gesture.release(at: 0.1)
        _ = gesture.press(at: 0.2)
        #expect(gesture.release(at: 5.0) == nil)
        #expect(gesture.press(at: 6.0) == [.stopAndTranscribe])
    }

    @Test func pressWhileLatchedStopsAndItsReleaseIsSilent() {
        var gesture = HotkeyGesture()
        latch(&gesture)
        #expect(gesture.press(at: 10) == [.stopAndTranscribe])
        #expect(gesture.release(at: 10.1) == nil)
        #expect(gesture.press(at: 11) == [.start])
    }

    @Test func pressBeforeTheStopPressIsReleasedStartsANewHold() {
        var gesture = HotkeyGesture()
        latch(&gesture)
        _ = gesture.press(at: 10)
        #expect(gesture.press(at: 10.2) == [.start])
        #expect(gesture.release(at: 12) == .stopAndTranscribe)
    }

    @Test func secondPressAtTheWindowEdgeIsLate() {
        var gesture = HotkeyGesture()
        _ = gesture.press(at: 0)
        _ = gesture.release(at: 0.1)
        #expect(gesture.press(at: 0.5) == [.cancel, .start])
    }

    // MARK: Modifier-only shortcuts

    @Test func modifierOnlyPressWhileLatchedArmsTheStop() {
        var gesture = HotkeyGesture()
        latch(&gesture)
        #expect(gesture.press(at: 10, modifierOnly: true) == [])
        #expect(gesture.release(at: 10.1) == .stopAndTranscribe)
        #expect(gesture.press(at: 11, modifierOnly: true) == [])
        #expect(gesture.tick(at: 11.2) == .start)
    }

    @Test func modifierOnlyArmedStopIsCancelledByAnotherKey() {
        var gesture = HotkeyGesture()
        latch(&gesture)
        _ = gesture.press(at: 10, modifierOnly: true)
        #expect(gesture.interrupt() == .cancel)
        #expect(gesture.release(at: 10.1) == nil)
    }

    @Test func modifierOnlyRepeatedPressWhileArmedDoesNothing() {
        var gesture = HotkeyGesture()
        latch(&gesture)
        _ = gesture.press(at: 10, modifierOnly: true)
        #expect(gesture.press(at: 10.05, modifierOnly: true) == [])
        #expect(gesture.release(at: 10.1) == .stopAndTranscribe)
    }

    @Test func modifierOnlyPressStartsOnlyOnceHeldPastTheThreshold() {
        var gesture = HotkeyGesture()
        #expect(gesture.press(at: 0, modifierOnly: true) == [])
        #expect(gesture.deadline == HotkeyGesture.chordHoldThreshold)
        #expect(gesture.tick(at: 0.1) == nil)
        #expect(gesture.tick(at: HotkeyGesture.chordHoldThreshold) == .start)
        #expect(gesture.deadline == nil)
        #expect(gesture.release(at: 2) == .stopAndTranscribe)
    }

    @Test func chordHoldThresholdIsShorterThanATap() {
        #expect(HotkeyGesture.chordHoldThreshold == 0.2)
        #expect(HotkeyGesture.chordHoldThreshold < HotkeyGesture.tapMaxDuration)
    }

    @Test func keyJoiningBeforeTheThresholdCancelsSilently() {
        var gesture = HotkeyGesture()
        _ = gesture.press(at: 0, modifierOnly: true)
        #expect(gesture.interrupt() == nil)
        #expect(gesture.deadline == nil)
        #expect(gesture.tick(at: 1) == nil)
        #expect(gesture.release(at: 1.1) == nil)
    }

    @Test func keyJoiningAfterTheThresholdCancelsTheRecording() {
        var gesture = HotkeyGesture()
        _ = gesture.press(at: 0, modifierOnly: true)
        _ = gesture.tick(at: 0.25)
        #expect(gesture.interrupt() == .cancel)
    }

    @Test func quickChordReleaseRecordsNothing() {
        var gesture = HotkeyGesture()
        _ = gesture.press(at: 0, modifierOnly: true)
        #expect(gesture.release(at: 0.1) == nil)
        #expect(gesture.tick(at: 5) == nil)
        #expect(gesture.press(at: 6, modifierOnly: true) == [])
    }

    @Test func chordDoubleTapStartsOnTheSecondReleaseAndLatches() {
        var gesture = HotkeyGesture()
        _ = gesture.press(at: 0, modifierOnly: true)
        _ = gesture.release(at: 0.1)
        #expect(gesture.press(at: 0.3, modifierOnly: true) == [])
        #expect(gesture.release(at: 0.4) == .start)
        #expect(gesture.tick(at: 5) == nil)
        #expect(gesture.press(at: 6, modifierOnly: true) == [])
        #expect(gesture.release(at: 6.1) == .stopAndTranscribe)
    }

    @Test func chordHeldPastTheThresholdThenTappedAgainLatches() {
        var gesture = HotkeyGesture()
        _ = gesture.press(at: 0, modifierOnly: true)
        #expect(gesture.tick(at: 0.2) == .start)
        #expect(gesture.release(at: 0.25) == nil)
        #expect(gesture.press(at: 0.4, modifierOnly: true) == [])
        #expect(gesture.release(at: 0.5) == nil)
        #expect(gesture.tick(at: 5) == nil)
    }

    @Test func pressAfterTheThresholdPassedUntickedStartsOnce() {
        var gesture = HotkeyGesture()
        _ = gesture.press(at: 0, modifierOnly: true)
        #expect(gesture.press(at: 0.5, modifierOnly: true) == [.start])
        #expect(gesture.release(at: 2) == .stopAndTranscribe)
    }

    @Test func keyJoiningTheSecondChordPressRecordsNothing() {
        var gesture = HotkeyGesture()
        _ = gesture.press(at: 0.07, modifierOnly: true)
        _ = gesture.release(at: 0.13)
        #expect(gesture.press(at: 0.16, modifierOnly: true) == [])
        #expect(gesture.deadline == 0.16 + HotkeyGesture.chordHoldThreshold)
        #expect(gesture.interrupt() == nil)
        #expect(gesture.deadline == nil)
        #expect(gesture.tick(at: 5) == nil)
    }

    @Test func secondChordPressHeldPastTheThresholdStartsAndLatches() {
        var gesture = HotkeyGesture()
        _ = gesture.press(at: 0, modifierOnly: true)
        _ = gesture.release(at: 0.1)
        _ = gesture.press(at: 0.2, modifierOnly: true)
        #expect(gesture.tick(at: 0.4) == .start)
        #expect(gesture.release(at: 1) == nil)
        #expect(gesture.tick(at: 5) == nil)
        #expect(gesture.press(at: 6, modifierOnly: true) == [])
        #expect(gesture.release(at: 6.1) == .stopAndTranscribe)
    }

    @Test func keyBetweenTwoChordTapsForgetsTheFirst() {
        var gesture = HotkeyGesture()
        _ = gesture.press(at: 0, modifierOnly: true)
        _ = gesture.release(at: 0.1)
        #expect(gesture.interrupt() == nil)
        #expect(gesture.deadline == nil)
        #expect(gesture.press(at: 0.2, modifierOnly: true) == [])
        #expect(gesture.release(at: 0.3) == nil)
        #expect(gesture.tick(at: 5) == nil)
    }

    @Test func resetKeepsAChordTapThatRecordedNothing() {
        var gesture = HotkeyGesture()
        _ = gesture.press(at: 0, modifierOnly: true)
        _ = gesture.release(at: 0.1)
        gesture.reset()
        _ = gesture.press(at: 0.2, modifierOnly: true)
        gesture.reset()
        #expect(gesture.release(at: 0.3) == .start)
    }

    @Test func resetKeepsAChordWaitingForItsThreshold() {
        var gesture = HotkeyGesture()
        _ = gesture.press(at: 0, modifierOnly: true)
        gesture.reset()
        #expect(gesture.tick(at: 0.2) == .start)
    }

    // MARK: Interrupt

    @Test func interruptWhileHoldingCancels() {
        var gesture = HotkeyGesture()
        _ = gesture.press(at: 0)
        #expect(gesture.interrupt() == .cancel)
        #expect(gesture.release(at: 1) == nil)
    }

    @Test func interruptWhileWaitingForTheSecondTapCancels() {
        var gesture = HotkeyGesture()
        _ = gesture.press(at: 0)
        _ = gesture.release(at: 0.1)
        #expect(gesture.interrupt() == .cancel)
        #expect(gesture.deadline == nil)
    }

    @Test func interruptDuringTheSecondPressCancels() {
        var gesture = HotkeyGesture()
        _ = gesture.press(at: 0)
        _ = gesture.release(at: 0.1)
        _ = gesture.press(at: 0.2)
        #expect(gesture.interrupt() == .cancel)
        #expect(gesture.press(at: 1) == [.start])
    }

    @Test func interruptWhileLatchedKeepsRecording() {
        var gesture = HotkeyGesture()
        latch(&gesture)
        #expect(gesture.interrupt() == nil)
        #expect(gesture.press(at: 10) == [.stopAndTranscribe])
    }

    @Test func interruptAfterTheStopPressOnlyForgetsTheRelease() {
        var gesture = HotkeyGesture()
        latch(&gesture)
        _ = gesture.press(at: 10)
        #expect(gesture.interrupt() == nil)
        #expect(gesture.press(at: 11) == [.start])
    }

    @Test func interruptWhenIdleDoesNothing() {
        var gesture = HotkeyGesture()
        #expect(gesture.interrupt() == nil)
    }

    // MARK: Recordings driven from elsewhere

    @Test func adoptedRecordingStopsOnTheNextPress() {
        var gesture = HotkeyGesture()
        gesture.adoptRunningRecording()
        #expect(gesture.press(at: 0) == [.stopAndTranscribe])
    }

    @Test func adoptingDuringAHoldChangesNothing() {
        var gesture = HotkeyGesture()
        _ = gesture.press(at: 0)
        gesture.adoptRunningRecording()
        #expect(gesture.release(at: 2) == .stopAndTranscribe)
    }

    @Test func adoptingWhileWaitingForTheSecondTapChangesNothing() {
        var gesture = HotkeyGesture()
        _ = gesture.press(at: 0)
        _ = gesture.release(at: 0.1)
        gesture.adoptRunningRecording()
        #expect(gesture.deadline == 0.5)
    }

    @Test func resetForgetsALatchedRecording() {
        var gesture = HotkeyGesture()
        latch(&gesture)
        gesture.reset()
        #expect(gesture.press(at: 10) == [.start])
    }

    @Test func resetForgetsAPendingTap() {
        var gesture = HotkeyGesture()
        _ = gesture.press(at: 0)
        _ = gesture.release(at: 0.1)
        gesture.reset()
        #expect(gesture.deadline == nil)
        #expect(gesture.tick(at: 1) == nil)
    }

    private func latch(_ gesture: inout HotkeyGesture) {
        _ = gesture.press(at: 0)
        _ = gesture.release(at: 0.1)
        _ = gesture.press(at: 0.2)
        _ = gesture.release(at: 0.3)
    }
}
