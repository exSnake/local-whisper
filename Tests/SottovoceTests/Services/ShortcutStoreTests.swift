import Carbon.HIToolbox
import CoreGraphics
import Testing
@testable import Sottovoce

struct ShortcutStoreTests {
    private let isolated = IsolatedDefaults()
    private let controlShift: CGEventFlags = [.maskControl, .maskShift]
    private let commandF5 = Shortcut(keyCode: UInt16(kVK_F5), modifiers: .maskCommand)

    private var store: ShortcutStore { ShortcutStore(defaults: isolated.defaults) }

    @Test func nothingSavedGivesCommandOptionAndASavedShortcutIsKept() {
        #expect(store.load(over: .default) == Shortcut(keyCode: nil, modifiers: [.maskCommand, .maskAlternate]))
        let controlShiftSpace = Shortcut(keyCode: UInt16(kVK_Space), modifiers: controlShift)
        store.save(controlShiftSpace)
        #expect(store.load(over: .default) == controlShiftSpace)
    }

    @Test func nothingSavedKeepsTheCurrentShortcut() {
        #expect(store.load(over: commandF5) == commandF5)
        #expect(store.load(over: .default) == .default)
    }

    @Test func savesTheKeyCodeAndTheModifierBits() {
        store.save(commandF5)
        #expect(isolated.defaults.object(forKey: "hotkeyKeyCode") as? Int == kVK_F5)
        #expect(isolated.defaults.object(forKey: "hotkeyModifiers") as? UInt64 == CGEventFlags.maskCommand.rawValue)
    }

    @Test func modifierOnlyShortcutIsSavedWithTheReservedKeyCode() {
        store.save(Shortcut(keyCode: nil, modifiers: controlShift))
        #expect(isolated.defaults.integer(forKey: "hotkeyKeyCode") == 65_535)
        #expect(store.load(over: .default) == Shortcut(keyCode: nil, modifiers: controlShift))
    }

    @Test func settingsPresetsSurviveSaveAndLoadInTheirOrder() {
        let presets = [
            Shortcut(keyCode: UInt16(kVK_Function), modifiers: []),
            Shortcut(keyCode: UInt16(kVK_Space), modifiers: controlShift),
            Shortcut(keyCode: UInt16(kVK_Space), modifiers: .maskAlternate),
            Shortcut(keyCode: UInt16(kVK_F5), modifiers: []),
            Shortcut(keyCode: nil, modifiers: [.maskAlternate, .maskCommand]),
        ]
        for preset in presets {
            store.save(preset)
            #expect(store.load(over: .default) == preset)
        }
    }

    @Test(arguments: [-1, 70_000])
    func keyCodeOutsideTheKeyRangeKeepsTheCurrentKey(_ saved: Int) {
        isolated.defaults.set(saved, forKey: "hotkeyKeyCode")
        isolated.defaults.set(CGEventFlags.maskAlternate.rawValue, forKey: "hotkeyModifiers")
        #expect(store.load(over: commandF5) == Shortcut(keyCode: UInt16(kVK_F5), modifiers: .maskAlternate))
    }

    @Test func valuesOfAnotherTypeAreIgnored() {
        isolated.defaults.set("49", forKey: "hotkeyKeyCode")
        isolated.defaults.set("1", forKey: "hotkeyModifiers")
        #expect(store.load(over: commandF5) == commandF5)
    }

    @Test func savedKeyWithoutModifiersKeepsTheCurrentModifiers() {
        isolated.defaults.set(kVK_F6, forKey: "hotkeyKeyCode")
        let controlShiftSpace = Shortcut(keyCode: UInt16(kVK_Space), modifiers: controlShift)
        #expect(store.load(over: controlShiftSpace) == Shortcut(keyCode: UInt16(kVK_F6), modifiers: controlShift))
    }

    @Test func invalidModifierOnlyShortcutFallsBackToTheDefault() {
        isolated.defaults.set(Shortcut.modifierOnlyStorageValue, forKey: "hotkeyKeyCode")
        isolated.defaults.set(CGEventFlags.maskShift.rawValue, forKey: "hotkeyModifiers")
        #expect(store.load(over: commandF5) == .default)
    }

    @Test func malformedKeyCodeOverAModifierOnlyShortcutKeepsItModifierOnly() {
        let chord = Shortcut(keyCode: nil, modifiers: [.maskAlternate, .maskCommand])
        isolated.defaults.set(70_000, forKey: "hotkeyKeyCode")
        #expect(store.load(over: chord) == chord)
    }
}
