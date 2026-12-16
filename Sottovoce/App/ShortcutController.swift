import Combine

/// Gives the settings views the dictation shortcut in use and the one way to change it.
@MainActor
final class ShortcutController: ObservableObject {
    private let hotkeys: HotkeyManager
    private let formatter: ShortcutFormatter

    /// `hotkeys` owns and saves the shortcut; `formatter` names its keycaps.
    init(hotkeys: HotkeyManager, formatter: ShortcutFormatter = ShortcutFormatter()) {
        self.hotkeys = hotkeys
        self.formatter = formatter
    }

    /// The shortcut in use.
    var shortcut: Shortcut {
        hotkeys.shortcut
    }

    /// One keycap label per modifier, in display order, then the key.
    var keycaps: [String] {
        formatter.parts(of: shortcut)
    }

    /// Whether `candidate` is the shortcut in use.
    func isCurrent(_ candidate: Shortcut) -> Bool {
        shortcut == candidate
    }

    /// Uses and saves `candidate`, unless it is a modifier-only shortcut with fewer than two
    /// modifiers, which leaves the current one in place.
    func apply(_ candidate: Shortcut) {
        objectWillChange.send()
        hotkeys.setHotkey(keyCode: candidate.keyCode, modifiers: candidate.modifiers)
    }
}
