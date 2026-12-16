import CoreGraphics

/// Builds keyboard events as the hotkey tap receives them. They are never posted.
enum KeyEvents {
    static func keyDown(_ keyCode: Int, _ flags: CGEventFlags = [], autorepeat: Bool = false) -> CGEvent {
        let event = make(keyCode, keyDown: true, flags)
        if autorepeat {
            event.setIntegerValueField(.keyboardEventAutorepeat, value: 1)
        }
        return event
    }

    static func keyUp(_ keyCode: Int, _ flags: CGEventFlags = []) -> CGEvent {
        make(keyCode, keyDown: false, flags)
    }

    /// A modifier key changed: `keyCode` is the modifier key, `flags` the modifiers held afterwards.
    static func flagsChanged(_ keyCode: Int, _ flags: CGEventFlags) -> CGEvent {
        let event = make(keyCode, keyDown: true, flags)
        event.type = .flagsChanged
        return event
    }

    private static func make(_ keyCode: Int, keyDown: Bool, _ flags: CGEventFlags) -> CGEvent {
        let event = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(keyCode), keyDown: keyDown)!
        event.flags = flags
        return event
    }
}
