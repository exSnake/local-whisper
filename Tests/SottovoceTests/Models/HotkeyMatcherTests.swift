import Carbon.HIToolbox
import CoreGraphics
import Testing
@testable import Sottovoce

struct HotkeyMatcherTests {
    private let controlShift: CGEventFlags = [.maskControl, .maskShift]
    private let chord = Shortcut(keyCode: nil, modifiers: [.maskControl, .maskShift])
    private let globe = Shortcut(keyCode: UInt16(kVK_Function), modifiers: [])
    private let controlShiftSpace = Shortcut(keyCode: UInt16(kVK_Space), modifiers: [.maskControl, .maskShift])

    // MARK: Key shortcut

    @Test func claimedPressRepeatAndReleaseNameTheirTransitions() {
        var matcher = HotkeyMatcher(shortcut: controlShiftSpace)

        #expect(matcher.handle(keyDown(kVK_Space, controlShift)) == Outcome(consumed: true, transition: .keyPressed))
        #expect(matcher.handle(keyDown(kVK_Space, controlShift, autorepeat: true)) == .consume)
        #expect(matcher.handle(keyDown(kVK_Space, controlShift)) == .consume)
        #expect(matcher.handle(keyUp(kVK_Space)) == Outcome(consumed: true, transition: .keyReleased))
        #expect(matcher.handle(keyUp(kVK_Space)) == .pass)
    }

    @Test func modifiersReleasedFirstReportUpWithoutConsumingAndTheReleaseIsStillConsumed() {
        var matcher = HotkeyMatcher(shortcut: controlShiftSpace)
        _ = matcher.handle(keyDown(kVK_Space, controlShift))

        #expect(matcher.handle(flagsChanged(kVK_Shift, .maskControl)) == Outcome(consumed: false, transition: .keyModifiersReleased))
        #expect(matcher.handle(keyUp(kVK_Space)) == .consume)
    }

    @Test func unclaimedPressForgetsTheClaimSoItsReleasePasses() {
        var matcher = HotkeyMatcher(shortcut: controlShiftSpace)
        _ = matcher.handle(keyDown(kVK_Space, controlShift))

        #expect(matcher.handle(keyDown(kVK_Space)) == .pass)
        #expect(matcher.handle(keyUp(kVK_Space)) == .pass)
    }

    @Test func globeKeyPressAndReleaseAreConsumed() {
        var matcher = HotkeyMatcher(shortcut: globe)

        #expect(matcher.handle(flagsChanged(kVK_Function, .maskSecondaryFn)) == Outcome(consumed: true, transition: .globePressed))
        #expect(matcher.handle(flagsChanged(kVK_Function, [])) == Outcome(consumed: true, transition: .globeReleased))
    }

    @Test func globeWithAnotherModifierPassesUntilFnIsReleased() {
        var matcher = HotkeyMatcher(shortcut: globe)

        #expect(matcher.handle(flagsChanged(kVK_Function, [.maskCommand, .maskSecondaryFn])) == .pass)
        #expect(matcher.handle(flagsChanged(kVK_Command, .maskSecondaryFn)) == .pass)
        #expect(matcher.handleFnMonitor(fnPressed: true, otherModifiersHeld: false) == nil)
        #expect(matcher.handle(flagsChanged(kVK_Function, [])) == .pass)
        #expect(matcher.handleFnMonitor(fnPressed: false, otherModifiersHeld: false) == nil)

        #expect(matcher.handle(flagsChanged(kVK_Function, .maskSecondaryFn)) == Outcome(consumed: true, transition: .globePressed))
    }

    @Test func aModifierJoiningTheHeldGlobeCancelsItUntilFnIsReleased() {
        var matcher = HotkeyMatcher(shortcut: globe)

        #expect(matcher.handle(flagsChanged(kVK_Function, .maskSecondaryFn)) == Outcome(consumed: true, transition: .globePressed))
        #expect(matcher.handle(flagsChanged(kVK_Shift, [.maskShift, .maskSecondaryFn])) == Outcome(consumed: false, transition: .globeCancelledByModifier))
        #expect(matcher.handle(flagsChanged(kVK_Shift, .maskSecondaryFn)) == .pass)
        #expect(matcher.handle(flagsChanged(kVK_Function, [])) == .pass)

        #expect(matcher.handle(flagsChanged(kVK_Function, .maskSecondaryFn)) == Outcome(consumed: true, transition: .globePressed))
    }

    @Test func aModifierLiftedFromTheHeldGlobeReleasesItUntilFnIsReleased() {
        var matcher = HotkeyMatcher(shortcut: Shortcut(keyCode: UInt16(kVK_Function), modifiers: .maskControl))

        #expect(matcher.handle(flagsChanged(kVK_Function, [.maskControl, .maskSecondaryFn])) == Outcome(consumed: true, transition: .globePressed))
        #expect(matcher.handle(flagsChanged(kVK_Control, .maskSecondaryFn)) == Outcome(consumed: false, transition: .globeModifiersReleased))
        #expect(matcher.handle(flagsChanged(kVK_Control, [.maskControl, .maskSecondaryFn])) == .pass)
        #expect(matcher.handle(flagsChanged(kVK_Function, .maskControl)) == .pass)
    }

    // MARK: Modifier-only shortcut

    @Test func chordTransitionsAreNeverConsumed() {
        var matcher = HotkeyMatcher(shortcut: chord)

        #expect(matcher.handle(flagsChanged(kVK_Shift, controlShift)) == Outcome(consumed: false, transition: .chordPressed))
        #expect(matcher.handle(flagsChanged(kVK_Shift, .maskControl)) == Outcome(consumed: false, transition: .chordReleased))
        _ = matcher.handle(flagsChanged(kVK_Control, []))
        _ = matcher.handle(flagsChanged(kVK_Shift, controlShift))
        #expect(matcher.handle(keyDown(kVK_ANSI_A, controlShift)) == Outcome(consumed: false, transition: .chordCancelledByKey))
        _ = matcher.handle(flagsChanged(kVK_Shift, []))
        _ = matcher.handle(flagsChanged(kVK_Shift, controlShift))
        #expect(matcher.handle(flagsChanged(kVK_Command, [.maskControl, .maskShift, .maskCommand])) == Outcome(consumed: false, transition: .chordCancelledByModifier))
    }

    @Test func transitionsFireTheirCallbacks() {
        let callbacks: [(HotkeyMatcher.Transition, HotkeyMatcher.Callback)] = [
            (.keyPressed, .down), (.keyReleased, .up), (.keyModifiersReleased, .up),
            (.globePressed, .down), (.globeReleased, .up),
            (.globeModifiersReleased, .up), (.globeCancelledByModifier, .cancel),
            (.chordPressed, .down), (.chordReleased, .up),
            (.chordCancelledByKey, .cancel), (.chordCancelledByModifier, .cancel),
        ]
        for (transition, callback) in callbacks {
            #expect(transition.callback == callback, "\(transition)")
        }
    }

    // MARK: Fn monitor

    @Test func fnMonitorReportsFnAloneOnceEvenAfterTheTap() {
        var matcher = HotkeyMatcher(shortcut: globe)

        #expect(matcher.handleFnMonitor(fnPressed: true, otherModifiersHeld: true) == nil)
        #expect(matcher.handleFnMonitor(fnPressed: true, otherModifiersHeld: false) == nil)
        #expect(matcher.handleFnMonitor(fnPressed: false, otherModifiersHeld: false) == nil)
        #expect(matcher.handleFnMonitor(fnPressed: true, otherModifiersHeld: false) == .down)
        #expect(matcher.handleFnMonitor(fnPressed: true, otherModifiersHeld: false) == nil)
        #expect(matcher.handleFnMonitor(fnPressed: false, otherModifiersHeld: true) == .up)

        _ = matcher.handle(flagsChanged(kVK_Function, .maskSecondaryFn))
        #expect(matcher.handleFnMonitor(fnPressed: true, otherModifiersHeld: false) == nil)
    }

    // MARK: Capture, reset and rebinding

    @Test func captureCancelsAHeldHotkeyAndIgnoresEverythingUntilItEnds() {
        var matcher = HotkeyMatcher(shortcut: controlShiftSpace)
        #expect(matcher.beginCapture() == nil)
        matcher.endCapture(heldModifiers: [])

        _ = matcher.handle(keyDown(kVK_Space, controlShift))
        #expect(matcher.beginCapture() == .cancel)
        #expect(matcher.isCapturing)
        #expect(matcher.beginCapture() == nil)
        #expect(matcher.handle(keyDown(kVK_Space, controlShift)) == .pass)
        #expect(matcher.handleFnMonitor(fnPressed: true, otherModifiersHeld: false) == nil)

        matcher.endCapture(heldModifiers: [])
        #expect(!matcher.isCapturing)
        #expect(matcher.handle(keyDown(kVK_Space, controlShift)) == Outcome(consumed: true, transition: .keyPressed))
    }

    @Test func modifiersHeldWhenCaptureEndsBlockTheChord() {
        var matcher = HotkeyMatcher(shortcut: chord)
        _ = matcher.beginCapture()
        matcher.endCapture(heldModifiers: .maskControl)

        #expect(matcher.handle(flagsChanged(kVK_Shift, controlShift)) == .pass)
        _ = matcher.handle(flagsChanged(kVK_Shift, []))
        #expect(matcher.handle(flagsChanged(kVK_Shift, controlShift)).transition == .chordPressed)
    }

    @Test func tapResetReportsUpOnlyWhenHeld() {
        var matcher = HotkeyMatcher(shortcut: controlShiftSpace)
        #expect(matcher.resetHeldState() == nil)

        _ = matcher.handle(keyDown(kVK_Space, controlShift))
        #expect(matcher.resetHeldState() == .up)
        #expect(matcher.handle(keyUp(kVK_Space)) == .pass)
    }

    @Test func stopForgetsTheHoldWithoutACallback() {
        var matcher = HotkeyMatcher(shortcut: controlShiftSpace)
        _ = matcher.handle(keyDown(kVK_Space, controlShift))

        #expect(matcher.stop() == nil)
        #expect(matcher.handle(keyUp(kVK_Space)) == .pass)
        #expect(matcher.resetHeldState() == nil)
    }

    @Test func stopCancelsAHeldOrJustReleasedChordOnly() {
        var matcher = HotkeyMatcher(shortcut: chord)
        #expect(matcher.stop() == nil)
        _ = matcher.handle(flagsChanged(kVK_Shift, controlShift))
        #expect(matcher.stop() == .cancel)
        _ = matcher.handle(flagsChanged(kVK_Shift, controlShift))
        _ = matcher.handle(flagsChanged(kVK_Shift, .maskControl))
        #expect(matcher.stop() == .cancel)
        #expect(matcher.stop() == nil)
    }

    @Test func rebindingCancelsTheHoldAndClearsTheChordBlock() {
        var matcher = HotkeyMatcher(shortcut: Shortcut(keyCode: UInt16(kVK_F5), modifiers: []))
        _ = matcher.handle(keyDown(kVK_F5))

        #expect(matcher.rebind(to: chord) == .cancel)
        #expect(matcher.shortcut == chord)
        #expect(matcher.handle(flagsChanged(kVK_Control, .maskControl)) == .pass)

        _ = matcher.handle(keyDown(kVK_ANSI_C, .maskControl))
        #expect(matcher.rebind(to: chord) == nil)
        #expect(matcher.handle(flagsChanged(kVK_Shift, controlShift)).transition == .chordPressed)
    }

    @Test func assigningTheShortcutKeepsTheChordBlock() {
        var matcher = HotkeyMatcher(shortcut: chord)
        _ = matcher.handle(flagsChanged(kVK_Control, .maskControl))
        _ = matcher.handle(keyDown(kVK_ANSI_C, .maskControl))

        matcher.shortcut = chord
        #expect(matcher.handle(flagsChanged(kVK_Shift, controlShift)) == .pass)
    }

    @Test func rebindingAcrossTheGlobeKeyForgetsTheMonitorPress() {
        var matcher = HotkeyMatcher(shortcut: globe)
        _ = matcher.handleFnMonitor(fnPressed: true, otherModifiersHeld: false)

        #expect(matcher.rebind(to: globe) == .cancel)
        #expect(matcher.handleFnMonitor(fnPressed: false, otherModifiersHeld: false) == nil)

        _ = matcher.handleFnMonitor(fnPressed: true, otherModifiersHeld: false)
        _ = matcher.rebind(to: controlShiftSpace)
        #expect(matcher.handleFnMonitor(fnPressed: false, otherModifiersHeld: false) == nil)
    }

    // MARK: Helpers

    private typealias Outcome = HotkeyMatcher.Outcome

    private func keyDown(_ keyCode: Int, _ flags: CGEventFlags = [], autorepeat: Bool = false) -> HotkeyEvent {
        HotkeyEvent(kind: .keyDown, keyCode: UInt16(keyCode), isAutorepeat: autorepeat, flags: flags)
    }

    private func keyUp(_ keyCode: Int, _ flags: CGEventFlags = []) -> HotkeyEvent {
        HotkeyEvent(kind: .keyUp, keyCode: UInt16(keyCode), isAutorepeat: false, flags: flags)
    }

    private func flagsChanged(_ keyCode: Int, _ flags: CGEventFlags) -> HotkeyEvent {
        HotkeyEvent(kind: .flagsChanged, keyCode: UInt16(keyCode), isAutorepeat: false, flags: flags)
    }
}
