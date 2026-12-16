import CoreGraphics
import Foundation

/// Collects the key events a `KeyEventPoster` would post, without posting them, along with
/// what the pasteboard held when each key went down and the pauses and waits around them.
final class PostedKeyEvents: @unchecked Sendable {
    struct Key: Equatable {
        let keyCode: Int64
        let isDown: Bool
        let shift: Bool
        let command: Bool
        let tag: Int64
        /// The Unicode string the event carries; empty for events built by `layoutFreeEvent`.
        var text: String = ""
    }

    /// A key event with no text of its own, so `Key.text` shows only what the poster set,
    /// whatever keyboard layout the test machine uses.
    static func layoutFreeEvent(source: CGEventSource?, keyCode: CGKeyCode, isDown: Bool) -> CGEvent? {
        let event = CGEvent(source: source)
        event?.type = isDown ? .keyDown : .keyUp
        event?.setIntegerValueField(.keyboardEventKeycode, value: Int64(keyCode))
        return event
    }

    private let lock = NSLock()
    private var keys: [Key] = []
    private var steps: [Step] = []
    private var clipboards: [String?] = []
    private var keyDownAction: (@Sendable () -> Void)?

    var all: [Key] {
        lock.withLock { keys }
    }

    /// Key events, pauses and waits, in order.
    var timeline: [Step] {
        lock.withLock { steps }
    }

    /// The pasteboard string at each key-down, in order.
    var clipboardAtEachKeyDown: [String?] {
        lock.withLock { clipboards }
    }

    /// Runs `action` every time a key-down is posted, after recording it.
    func whenKeyGoesDown(_ action: @escaping @Sendable () -> Void) {
        lock.withLock { keyDownAction = action }
    }

    func record(_ event: CGEvent, clipboard: String?) {
        let key = Key(
            keyCode: event.getIntegerValueField(.keyboardEventKeycode),
            isDown: event.type == .keyDown,
            shift: event.flags.contains(.maskShift),
            command: event.flags.contains(.maskCommand),
            tag: event.getIntegerValueField(.eventSourceUserData),
            text: Self.text(of: event)
        )
        let action = lock.withLock {
            keys.append(key)
            steps.append(.key(key))
            if key.isDown {
                clipboards.append(clipboard)
            }
            return key.isDown ? keyDownAction : nil
        }
        action?()
    }

    private static func text(of event: CGEvent) -> String {
        var length = 0
        var codeUnits = [UniChar](repeating: 0, count: 32)
        event.keyboardGetUnicodeString(maxStringLength: codeUnits.count, actualStringLength: &length, unicodeString: &codeUnits)
        return String(utf16CodeUnits: codeUnits, count: length)
    }

    func recordPause(_ duration: Duration) {
        lock.withLock { steps.append(.pause(duration)) }
    }

    func recordWait(_ duration: Duration) {
        lock.withLock { steps.append(.wait(duration)) }
    }
}
