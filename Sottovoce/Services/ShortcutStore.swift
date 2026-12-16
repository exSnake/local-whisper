import CoreGraphics
import Foundation

/// Reads and writes the shortcut under the `hotkeyKeyCode` and `hotkeyModifiers` defaults keys.
struct ShortcutStore {
    private let defaults: UserDefaults

    /// `defaults` holds the saved shortcut; the app uses the standard domain.
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// The saved shortcut laid over `current`. A missing or malformed key code keeps the key of
    /// `current`, missing modifiers keep its modifiers, and an unusable result gives `Shortcut.default`.
    func load(over current: Shortcut) -> Shortcut {
        var keyCode = current.keyCode
        var modifiers = current.modifiers
        if let savedKeyCode = defaults.object(forKey: "hotkeyKeyCode") as? Int {
            keyCode = savedKeyCode == Shortcut.modifierOnlyStorageValue ? nil : UInt16(exactly: savedKeyCode) ?? keyCode
        }
        if let savedModifiers = defaults.object(forKey: "hotkeyModifiers") as? UInt64 {
            modifiers = CGEventFlags(rawValue: savedModifiers)
        }
        let loaded = Shortcut(keyCode: keyCode, modifiers: modifiers)
        return loaded.isValid ? loaded : .default
    }

    /// Saves `shortcut`, writing `Shortcut.modifierOnlyStorageValue` as the key code of a modifier-only one.
    func save(_ shortcut: Shortcut) {
        defaults.set(shortcut.keyCode.map(Int.init) ?? Shortcut.modifierOnlyStorageValue, forKey: "hotkeyKeyCode")
        defaults.set(shortcut.modifiers.rawValue, forKey: "hotkeyModifiers")
    }
}
