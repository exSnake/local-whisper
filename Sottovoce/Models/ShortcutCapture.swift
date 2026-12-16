import Carbon.HIToolbox
import CoreGraphics

/// Decides what the shortcut recorder does with each key event while it records.
///
/// A key with at least one modifier is accepted on key down. Modifiers pressed without a key
/// are collected until all are released, then accepted if they form a valid modifier-only
/// shortcut. Escape cancels.
struct ShortcutCapture {
    /// Every modifier held since the last moment no modifier was down.
    private var heldChord: CGEventFlags = []
    private var keyPressedDuringChord = false

    /// The decision for `input`, updating the chord in progress.
    mutating func handle(_ input: Input) -> Decision {
        switch input {
        case .modifiersChanged(let held):
            return modifiersChanged(to: held)
        case .keyDown(let keyCode, let modifiers):
            return keyDown(keyCode, modifiers: modifiers)
        }
    }

    private mutating func modifiersChanged(to held: CGEventFlags) -> Decision {
        guard held.isEmpty else {
            heldChord.formUnion(held)
            return .pass
        }

        let chord = heldChord
        let keyPressed = keyPressedDuringChord
        heldChord = []
        keyPressedDuringChord = false
        guard !keyPressed, Shortcut.isValidModifierOnlyShortcut(chord) else { return .pass }
        return .accept(Shortcut(keyCode: nil, modifiers: chord))
    }

    private mutating func keyDown(_ keyCode: UInt16, modifiers: CGEventFlags) -> Decision {
        if !heldChord.isEmpty {
            keyPressedDuringChord = true
        }
        if keyCode == UInt16(kVK_Escape) {
            return .cancel
        }
        if modifiers.isEmpty && !Self.isFunctionKey(keyCode) && !Shortcut.isGlobeKey(keyCode) {
            return .beep
        }
        return .accept(Shortcut(keyCode: keyCode, modifiers: modifiers))
    }

    private static func isFunctionKey(_ keyCode: UInt16) -> Bool {
        keyCode >= UInt16(kVK_F1) && keyCode <= UInt16(kVK_F20)
    }
}
