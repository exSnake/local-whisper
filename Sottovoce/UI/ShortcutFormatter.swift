import Carbon.HIToolbox
import CoreGraphics

/// Turns a shortcut into the keycaps shown to the user: the Globe key and the modifier glyphs in the
/// order Globe ⌃ ⌥ ⇧ ⌘, then the key name.
struct ShortcutFormatter {
    /// Gives the character a key types on the keyboard layout, or `nil` when it has none.
    typealias KeyNameLookup = (UInt16) -> String?

    private static let namedKeys: [Int: String] = [
        kVK_Space: "Space", kVK_Return: "Return", kVK_Tab: "Tab", kVK_Escape: "Esc",
        kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4",
        kVK_F5: "F5", kVK_F6: "F6", kVK_F7: "F7", kVK_F8: "F8",
        kVK_F9: "F9", kVK_F10: "F10", kVK_F11: "F11", kVK_F12: "F12",
        kVK_F13: "F13", kVK_F14: "F14", kVK_F15: "F15", kVK_F16: "F16",
        kVK_F17: "F17", kVK_F18: "F18", kVK_F19: "F19", kVK_F20: "F20",
    ]

    private static let modifierKeycaps: [(flag: CGEventFlags, keycap: Keycap)] = [
        (.maskSecondaryFn, .globe), (.maskControl, .label("⌃")), (.maskAlternate, .label("⌥")),
        (.maskShift, .label("⇧")), (.maskCommand, .label("⌘")),
    ]

    private let keyName: KeyNameLookup

    /// `keyName` names keys without a fixed name; the app reads the current keyboard layout.
    init(keyName: @escaping KeyNameLookup = KeyboardLayout.character(for:)) {
        self.keyName = keyName
    }

    /// The shortcut as one line of text for logs, such as `⌃⇧Space`, with the Globe key as `Globe`.
    func string(for shortcut: Shortcut) -> String {
        keycaps(of: shortcut).map(\.text).joined()
    }

    /// One keycap per modifier, in display order, then the key when there is one.
    func keycaps(of shortcut: Shortcut) -> [Keycap] {
        let modifiers = Self.modifierKeycaps.filter { shortcut.modifiers.contains($0.flag) }.map(\.keycap)
        guard let keyCode = shortcut.keyCode else { return modifiers }
        return modifiers + [keycap(of: keyCode)]
    }

    private func keycap(of keyCode: UInt16) -> Keycap {
        if Shortcut.isGlobeKey(keyCode) { return .globe }
        if let fixed = Self.namedKeys[Int(keyCode)] { return .label(fixed) }
        return .label(keyName(keyCode)?.uppercased() ?? "Key\(keyCode)")
    }
}
