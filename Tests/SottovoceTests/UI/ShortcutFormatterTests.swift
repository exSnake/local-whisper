import Carbon.HIToolbox
import CoreGraphics
import Testing
@testable import Sottovoce

struct ShortcutFormatterTests {
    private let noLayout = ShortcutFormatter(keyName: { _ in nil })

    @Test func modifiersComeInMenuOrderBeforeTheKey() {
        let shortcut = Shortcut(keyCode: UInt16(kVK_Space), modifiers: [.maskCommand, .maskShift, .maskAlternate, .maskControl, .maskSecondaryFn])
        #expect(noLayout.string(for: shortcut) == "Globe⌃⌥⇧⌘Space")
        #expect(noLayout.keycaps(of: shortcut) == [.globe, .label("⌃"), .label("⌥"), .label("⇧"), .label("⌘"), .label("Space")])
    }

    @Test func modifierOnlyShortcutShowsOnlyItsModifiers() {
        let shortcut = Shortcut(keyCode: nil, modifiers: [.maskCommand, .maskAlternate])
        #expect(noLayout.string(for: shortcut) == "⌥⌘")
        #expect(noLayout.keycaps(of: shortcut) == [.label("⌥"), .label("⌘")])
    }

    @Test func everyPresetGivesOneKeycapPerModifierAndKey() {
        let presets: [(shortcut: Shortcut, parts: [String])] = [
            (Shortcut(keyCode: UInt16(kVK_Function), modifiers: []), ["Globe"]),
            (Shortcut(keyCode: UInt16(kVK_Space), modifiers: [.maskControl, .maskShift]), ["⌃", "⇧", "Space"]),
            (Shortcut(keyCode: UInt16(kVK_Space), modifiers: [.maskAlternate]), ["⌥", "Space"]),
            (Shortcut(keyCode: UInt16(kVK_F5), modifiers: []), ["F5"]),
            (Shortcut(keyCode: nil, modifiers: [.maskAlternate, .maskCommand]), ["⌥", "⌘"]),
        ]
        for preset in presets {
            #expect(noLayout.keycaps(of: preset.shortcut).map(\.text) == preset.parts)
        }
    }

    @Test func globeKeyWithModifiersComesAfterThem() {
        let shortcut = Shortcut(keyCode: UInt16(kVK_Function), modifiers: [.maskShift, .maskControl])
        #expect(noLayout.keycaps(of: shortcut) == [.label("⌃"), .label("⇧"), .globe])
    }

    @Test func namedKeysIgnoreTheLayout() {
        let named: [(keyCode: Int, shown: String)] = [
            (kVK_Space, "Space"), (kVK_Return, "Return"), (kVK_Tab, "Tab"), (kVK_Escape, "Esc"),
            (kVK_Function, "Globe"), (179, "Globe"),
            (kVK_F1, "F1"), (kVK_F2, "F2"), (kVK_F3, "F3"), (kVK_F4, "F4"),
            (kVK_F5, "F5"), (kVK_F6, "F6"), (kVK_F7, "F7"), (kVK_F8, "F8"),
            (kVK_F9, "F9"), (kVK_F10, "F10"), (kVK_F11, "F11"), (kVK_F12, "F12"),
        ]
        let layout = ShortcutFormatter(keyName: { _ in "x" })
        for key in named {
            #expect(layout.string(for: Shortcut(keyCode: UInt16(key.keyCode), modifiers: [])) == key.shown)
        }
    }

    @Test func everyFunctionKeyTheRecorderAcceptsAloneHasItsName() {
        let layout = ShortcutFormatter(keyName: { _ in nil })
        for keyCode in Shortcut.functionKeys {
            #expect(layout.string(for: Shortcut(keyCode: keyCode, modifiers: [])).hasPrefix("F"))
        }
    }

    @Test func otherKeysAreNamedByTheLayoutInUppercase() {
        let formatter = ShortcutFormatter(keyName: { $0 == UInt16(kVK_ANSI_A) ? "à" : nil })
        #expect(formatter.string(for: Shortcut(keyCode: UInt16(kVK_ANSI_A), modifiers: .maskCommand)) == "⌘À")
    }

    @Test func keyTheLayoutCannotNameShowsItsCode() {
        #expect(noLayout.string(for: Shortcut(keyCode: UInt16(kVK_Help), modifiers: .maskControl)) == "⌃Key114")
    }

    @Test func layoutIsAskedOnlyAboutTheKey() {
        var asked: [UInt16] = []
        let formatter = ShortcutFormatter(keyName: { asked.append($0); return nil })
        _ = formatter.string(for: Shortcut(keyCode: nil, modifiers: [.maskControl, .maskShift]))
        _ = formatter.string(for: Shortcut(keyCode: UInt16(kVK_ANSI_Q), modifiers: [.maskControl, .maskShift]))
        #expect(asked == [UInt16(kVK_ANSI_Q)])
    }

    @Test func keycapsDrawTheGlobeKeyAsItsOwnCase() {
        let shortcut = Shortcut(keyCode: UInt16(kVK_Function), modifiers: [.maskControl])
        #expect(noLayout.keycaps(of: shortcut) == [.label("⌃"), .globe])
    }
}
