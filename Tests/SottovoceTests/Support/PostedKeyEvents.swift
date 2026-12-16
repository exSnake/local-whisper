import CoreGraphics
import Foundation

/// Collects the key events a `TextInjectionService` would post, without posting them.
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

    var all: [Key] {
        lock.withLock { keys }
    }

    func record(_ event: CGEvent) {
        let key = Key(
            keyCode: event.getIntegerValueField(.keyboardEventKeycode),
            isDown: event.type == .keyDown,
            shift: event.flags.contains(.maskShift),
            command: event.flags.contains(.maskCommand),
            tag: event.getIntegerValueField(.eventSourceUserData)
        )
        lock.withLock { keys.append(key) }
    }
}
