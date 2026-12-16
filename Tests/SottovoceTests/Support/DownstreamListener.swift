import Carbon.HIToolbox
import CoreGraphics
@testable import Sottovoce

/// An app behind the hotkey tap. It receives only the tap events the tap lets through, follows the
/// modifiers their flagsChanged events show, and runs its own bare Globe shortcut on them.
@MainActor
final class DownstreamListener {
    private static let modifiers = Shortcut.chordModifiers.union(.maskSecondaryFn)

    private let store = IsolatedDefaults()
    private let manager: HotkeyManager
    private let callbacks: HotkeyCallbacks
    private var replay = GestureReplay()
    private var physicalModifiers: CGEventFlags = []
    private var shownModifiers: CGEventFlags = []

    init() {
        let shortcuts = ShortcutStore(defaults: store.defaults)
        shortcuts.save(Shortcut(keyCode: UInt16(kVK_Function), modifiers: []))
        manager = HotkeyManager(store: shortcuts)
        manager.loadSavedHotkey()
        callbacks = HotkeyCallbacks(observing: manager)
    }

    /// Takes in a tap event; `consumed` tells whether the hotkey tap kept it from going further.
    func receive(_ event: CGEvent, consumed: Bool) async {
        let isModifierChange = event.type == .flagsChanged
        if isModifierChange {
            physicalModifiers = event.flags.intersection(Self.modifiers)
        }
        guard !consumed else { return }
        if isModifierChange {
            shownModifiers = event.flags.intersection(Self.modifiers)
        }
        let before = callbacks.received.count
        _ = manager.handleEvent(event)
        replay.play(Array(await callbacks.settled().dropFirst(before)))
    }

    /// The modifiers still shown as held although the keyboard has released them.
    var releasedModifiersStillShown: CGEventFlags {
        shownModifiers.subtracting(physicalModifiers)
    }

    /// Lets the double-tap window pass. Returns whether the listener's Globe shortcut has no recording
    /// latched or held, which is required once Fn is physically up.
    func leavesNoRecordingOnceFnIsUp() -> Bool {
        let nothingLeft = replay.letTheTapWindowPass()
        return nothingLeft || physicalModifiers.contains(.maskSecondaryFn)
    }
}
