import CoreGraphics
import Foundation

/// Collects the key events a `TextInjectionService` would post, without posting them,
/// along with what the pasteboard held when each key went down.
final class PostedKeyEvents: @unchecked Sendable {
    struct Key: Equatable {
        let keyCode: Int64
        let isDown: Bool
        let shift: Bool
        let command: Bool
        let tag: Int64
    }

    private let lock = NSLock()
    private var keys: [Key] = []
    private var clipboards: [String?] = []
    private var keyDownAction: (@Sendable () -> Void)?

    var all: [Key] {
        lock.withLock { keys }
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
            tag: event.getIntegerValueField(.eventSourceUserData)
        )
        let action = lock.withLock {
            keys.append(key)
            if key.isDown {
                clipboards.append(clipboard)
            }
            return key.isDown ? keyDownAction : nil
        }
        action?()
    }
}
