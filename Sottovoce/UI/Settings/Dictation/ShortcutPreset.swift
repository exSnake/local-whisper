import Carbon.HIToolbox

/// A shortcut offered in the Presets menu.
struct ShortcutPreset: Identifiable, Equatable {
    let title: String
    let shortcut: Shortcut

    var id: String { title }

    /// The presets in menu order.
    static let all: [ShortcutPreset] = [
        ShortcutPreset(title: "Globe key", shortcut: Shortcut(keyCode: UInt16(kVK_Function), modifiers: [])),
        ShortcutPreset(title: "⌃⇧Space", shortcut: Shortcut(keyCode: UInt16(kVK_Space), modifiers: [.maskControl, .maskShift])),
        ShortcutPreset(title: "⌥Space", shortcut: Shortcut(keyCode: UInt16(kVK_Space), modifiers: [.maskAlternate])),
        ShortcutPreset(title: "F5", shortcut: Shortcut(keyCode: UInt16(kVK_F5), modifiers: [])),
        ShortcutPreset(title: "⌥⌘", shortcut: Shortcut(keyCode: nil, modifiers: [.maskAlternate, .maskCommand])),
    ]
}
