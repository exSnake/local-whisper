import Carbon.HIToolbox
import CoreGraphics

/// Turns a shortcut into the text shown to the user: modifier glyphs in the order
/// 🌐 ⌃ ⌥ ⇧ ⌘, then the key name.
struct ShortcutFormatter {
    /// Gives the character a key types on the keyboard layout, or `nil` when it has none.
    typealias KeyNameLookup = (UInt16) -> String?

    private static let namedKeys: [Int: String] = [
        kVK_Space: "Space", kVK_Return: "Return", kVK_Tab: "Tab", kVK_Escape: "Esc",
        kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4",
        kVK_F5: "F5", kVK_F6: "F6", kVK_F7: "F7", kVK_F8: "F8",
        kVK_F9: "F9", kVK_F10: "F10", kVK_F11: "F11", kVK_F12: "F12",
    ]

    private static let globeGlyph = "🌐"

    private static let modifierGlyphs: [(flag: CGEventFlags, glyph: String)] = [
        (.maskSecondaryFn, globeGlyph), (.maskControl, "⌃"), (.maskAlternate, "⌥"), (.maskShift, "⇧"), (.maskCommand, "⌘"),
    ]

    private let keyName: KeyNameLookup

    /// `keyName` names keys without a fixed name; the app reads the current keyboard layout.
    init(keyName: @escaping KeyNameLookup = KeyboardLayout.character(for:)) {
        self.keyName = keyName
    }

    /// The shortcut as one string, such as `⌃⇧Space`.
    func string(for shortcut: Shortcut) -> String {
        parts(of: shortcut).joined()
    }

    /// One glyph per modifier, in display order, then the key name when there is a key.
    func parts(of shortcut: Shortcut) -> [String] {
        let glyphs = Self.modifierGlyphs.filter { shortcut.modifiers.contains($0.flag) }.map(\.glyph)
        guard let keyCode = shortcut.keyCode else { return glyphs }
        return glyphs + [name(of: keyCode)]
    }

    /// The keycaps of the shortcut in display order, with the Globe key as its own case.
    func keycaps(of shortcut: Shortcut) -> [Keycap] {
        parts(of: shortcut).map { $0 == Self.globeGlyph ? .globe : .label($0) }
    }

    private func name(of keyCode: UInt16) -> String {
        if Shortcut.isGlobeKey(keyCode) { return Self.globeGlyph }
        if let fixed = Self.namedKeys[Int(keyCode)] { return fixed }
        return keyName(keyCode)?.uppercased() ?? "Key\(keyCode)"
    }
}
