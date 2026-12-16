import Carbon.HIToolbox
import CoreGraphics
import Testing
@testable import Sottovoce

struct ShortcutCaptureTests {
    private func feed(_ inputs: [ShortcutCapture.Input]) -> [ShortcutCapture.Decision] {
        var capture = ShortcutCapture()
        return inputs.map { capture.handle($0) }
    }

    @Test func keyWithAModifierIsAccepted() {
        let decisions = feed([.keyDown(keyCode: UInt16(kVK_ANSI_D), modifiers: .maskCommand)])
        #expect(decisions == [.accept(Shortcut(keyCode: UInt16(kVK_ANSI_D), modifiers: .maskCommand))])
    }

    @Test func bareKeyBeeps() {
        #expect(feed([.keyDown(keyCode: UInt16(kVK_ANSI_D), modifiers: [])]) == [.beep])
        #expect(feed([.keyDown(keyCode: UInt16(kVK_Space), modifiers: [])]) == [.beep])
    }

    @Test func bareFunctionKeyBeepsBecauseTheFunctionKeyRangeIsEmpty() {
        #expect(UInt16(kVK_F1) > UInt16(kVK_F20))
        #expect(feed([.keyDown(keyCode: UInt16(kVK_F5), modifiers: [])]) == [.beep])
        #expect(feed([.keyDown(keyCode: UInt16(kVK_F1), modifiers: [])]) == [.beep])
        #expect(feed([.keyDown(keyCode: UInt16(kVK_F20), modifiers: [])]) == [.beep])
    }

    @Test(arguments: [UInt16(kVK_Function), 179])
    func bareGlobeKeyIsAccepted(keyCode: UInt16) {
        #expect(feed([.keyDown(keyCode: keyCode, modifiers: [])]) == [.accept(Shortcut(keyCode: keyCode, modifiers: []))])
    }

    @Test func escapeCancelsWithOrWithoutModifiers() {
        #expect(feed([.keyDown(keyCode: UInt16(kVK_Escape), modifiers: [])]) == [.cancel])
        #expect(feed([.keyDown(keyCode: UInt16(kVK_Escape), modifiers: .maskCommand)]) == [.cancel])
    }

    @Test func modifierChangesPassWhileAnyModifierIsHeld() {
        let decisions = feed([.modifiersChanged(.maskControl), .modifiersChanged([.maskControl, .maskShift])])
        #expect(decisions == [.pass, .pass])
    }

    @Test func modifierChordIsAcceptedOnFullRelease() {
        let decisions = feed([
            .modifiersChanged(.maskControl),
            .modifiersChanged([.maskControl, .maskAlternate]),
            .modifiersChanged([]),
        ])
        #expect(decisions == [.pass, .pass, .accept(Shortcut(keyCode: nil, modifiers: [.maskControl, .maskAlternate]))])
    }

    @Test func chordIsTheUnionOfEveryModifierHeldUntilRelease() {
        let decisions = feed([
            .modifiersChanged(.maskControl),
            .modifiersChanged([.maskControl, .maskShift]),
            .modifiersChanged(.maskShift),
            .modifiersChanged([.maskShift, .maskCommand]),
            .modifiersChanged([]),
        ])
        #expect(decisions.last == .accept(Shortcut(keyCode: nil, modifiers: [.maskControl, .maskShift, .maskCommand])))
    }

    @Test func singleModifierReleaseRecordsNothing() {
        #expect(feed([.modifiersChanged(.maskCommand), .modifiersChanged([])]) == [.pass, .pass])
    }

    @Test func releaseWithoutAChordRecordsNothing() {
        #expect(feed([.modifiersChanged([])]) == [.pass])
    }

    @Test func keyPressedDuringTheChordSuppressesTheChord() {
        let decisions = feed([
            .modifiersChanged([.maskControl, .maskShift]),
            .keyDown(keyCode: UInt16(kVK_ANSI_A), modifiers: [.maskControl, .maskShift]),
            .modifiersChanged([]),
        ])
        #expect(decisions == [
            .pass,
            .accept(Shortcut(keyCode: UInt16(kVK_ANSI_A), modifiers: [.maskControl, .maskShift])),
            .pass,
        ])
    }

    @Test func escapeDuringTheChordAlsoSuppressesTheChord() {
        let decisions = feed([
            .modifiersChanged([.maskControl, .maskShift]),
            .keyDown(keyCode: UInt16(kVK_Escape), modifiers: [.maskControl, .maskShift]),
            .modifiersChanged([]),
        ])
        #expect(decisions == [.pass, .cancel, .pass])
    }

    @Test func releaseStartsANewChord() {
        let decisions = feed([
            .modifiersChanged([.maskControl, .maskShift]),
            .keyDown(keyCode: UInt16(kVK_ANSI_A), modifiers: [.maskControl, .maskShift]),
            .modifiersChanged([]),
            .modifiersChanged([.maskAlternate, .maskCommand]),
            .modifiersChanged([]),
        ])
        #expect(decisions.last == .accept(Shortcut(keyCode: nil, modifiers: [.maskAlternate, .maskCommand])))
    }

    @Test func keyBeforeAnyModifierLeavesTheNextChordIntact() {
        let decisions = feed([
            .keyDown(keyCode: UInt16(kVK_ANSI_A), modifiers: []),
            .modifiersChanged([.maskControl, .maskShift]),
            .modifiersChanged([]),
        ])
        #expect(decisions == [.beep, .pass, .accept(Shortcut(keyCode: nil, modifiers: [.maskControl, .maskShift]))])
    }
}
