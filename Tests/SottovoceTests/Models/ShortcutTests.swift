import Carbon.HIToolbox
import CoreGraphics
import Testing
@testable import Sottovoce

struct ShortcutTests {
    @Test func modifierOnlyShortcutNeedsTwoChordModifiersAndNothingElse() {
        #expect(Shortcut.isValidModifierOnlyShortcut([.maskControl, .maskShift]))
        #expect(Shortcut.isValidModifierOnlyShortcut([.maskCommand, .maskAlternate]))
        #expect(Shortcut.isValidModifierOnlyShortcut([.maskControl, .maskAlternate, .maskShift, .maskCommand]))
        #expect(!Shortcut.isValidModifierOnlyShortcut([.maskCommand]))
        #expect(!Shortcut.isValidModifierOnlyShortcut([]))
        #expect(!Shortcut.isValidModifierOnlyShortcut([.maskControl, .maskSecondaryFn]))
        #expect(!Shortcut.isValidModifierOnlyShortcut([.maskControl, .maskShift, .maskSecondaryFn]))
    }

    @Test func chordModifiers() {
        #expect(Shortcut.chordModifiers == [.maskControl, .maskAlternate, .maskShift, .maskCommand])
    }

    @Test func defaultIsCommandOptionHeldTogether() {
        #expect(Shortcut.default == Shortcut(keyCode: nil, modifiers: [.maskCommand, .maskAlternate]))
        #expect(Shortcut.default.isValid)
    }

    @Test func modifierOnlyStorageValueIsTheLargestKeyCode() {
        #expect(Shortcut.modifierOnlyStorageValue == 65_535)
    }

    @Test func anyShortcutWithAKeyIsValid() {
        #expect(Shortcut(keyCode: UInt16(kVK_F5), modifiers: []).isValid)
        #expect(Shortcut(keyCode: UInt16(kVK_ANSI_A), modifiers: .maskSecondaryFn).isValid)
    }

    @Test func shortcutWithoutAKeyIsValidOnlyWithAModifierChord() {
        #expect(Shortcut(keyCode: nil, modifiers: [.maskAlternate, .maskCommand]).isValid)
        #expect(!Shortcut(keyCode: nil, modifiers: .maskCommand).isValid)
        #expect(!Shortcut(keyCode: nil, modifiers: []).isValid)
    }

    @Test(arguments: [UInt16(kVK_Function), 179])
    func fnAndGlobeKeyCodesAreTheGlobeKey(_ keyCode: UInt16) {
        #expect(Shortcut.isGlobeKey(keyCode))
        #expect(Shortcut(keyCode: keyCode, modifiers: []).usesGlobeKey)
    }

    @Test func otherKeysAreNotTheGlobeKey() {
        #expect(!Shortcut.isGlobeKey(nil))
        #expect(!Shortcut.isGlobeKey(UInt16(kVK_F5)))
        #expect(!Shortcut(keyCode: nil, modifiers: [.maskControl, .maskShift]).usesGlobeKey)
        #expect(!Shortcut.default.usesGlobeKey)
    }
}
