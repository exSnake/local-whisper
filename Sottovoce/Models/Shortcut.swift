import Carbon.HIToolbox
import CoreGraphics

/// The dictation shortcut: a key with modifiers, or modifiers alone, and the rules that decide
/// which combinations are usable.
struct Shortcut: Equatable {
    /// The modifiers that can form a modifier-only shortcut.
    static let chordModifiers: CGEventFlags = [.maskControl, .maskAlternate, .maskShift, .maskCommand]

    /// The shortcut used when none is saved or the saved one is unusable: Control, Shift and Space.
    static let `default` = Shortcut(keyCode: UInt16(kVK_Space), modifiers: [.maskControl, .maskShift])

    /// Key code saved for a modifier-only shortcut. It fits in a `UInt16`, so builds that
    /// predate modifier-only shortcuts still load it, and no real key uses it.
    static let modifierOnlyStorageValue = Int(UInt16.max)

    /// The key, or `nil` for a shortcut made only of modifiers.
    let keyCode: UInt16?
    let modifiers: CGEventFlags

    /// Whether `modifiers` can be used as a shortcut on their own: at least two of Control, Option, Shift and Command.
    static func isValidModifierOnlyShortcut(_ modifiers: CGEventFlags) -> Bool {
        let chord = modifiers.intersection(chordModifiers)
        let count = [CGEventFlags.maskControl, .maskAlternate, .maskShift, .maskCommand].filter { chord.contains($0) }.count
        return chord == modifiers && count >= 2
    }

    /// Whether `keyCode` is the Fn key or the Globe key of newer keyboards.
    static func isGlobeKey(_ keyCode: UInt16?) -> Bool {
        keyCode == 63 || keyCode == 179
    }

    /// Whether the shortcut can be used: it has a key, or valid modifiers alone.
    var isValid: Bool {
        keyCode != nil || Self.isValidModifierOnlyShortcut(modifiers)
    }

    /// Whether the key is Fn or Globe.
    var usesGlobeKey: Bool {
        Self.isGlobeKey(keyCode)
    }
}
