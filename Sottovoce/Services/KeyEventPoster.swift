import CoreGraphics
import Foundation

/// Posts one key press as a tagged key-down and key-up pair.
struct KeyEventPoster: Sendable {
    /// Stored in `.eventSourceUserData` of every event posted here, so the hotkey tap can tell them from the user's keys.
    static let syntheticEventTag: Int64 = 0x4C57_5350

    private let makeEvent: @Sendable (CGEventSource?, CGKeyCode, Bool) -> CGEvent?
    private let post: @Sendable (CGEvent) -> Void
    private let pause: @Sendable (Duration) -> Void

    /// `makeEvent` builds a key-down or key-up event, `post` delivers it and `pause` blocks the calling thread.
    /// The app builds keyboard `CGEvent`s, posts them to the HID event tap and pauses with `usleep`.
    init(
        makeEvent: @escaping @Sendable (CGEventSource?, CGKeyCode, Bool) -> CGEvent? = {
            CGEvent(keyboardEventSource: $0, virtualKey: $1, keyDown: $2)
        },
        post: @escaping @Sendable (CGEvent) -> Void = { $0.post(tap: .cghidEventTap) },
        pause: @escaping @Sendable (Duration) -> Void = { usleep(useconds_t($0 / .microseconds(1))) }
    ) {
        self.makeEvent = makeEvent
        self.post = post
        self.pause = pause
    }

    /// Builds both events from `source`, sets `flags` on them when given, then posts the key-down,
    /// pauses for `hold`, posts the key-up and pauses for `settle` when it is longer than zero.
    /// Throws before posting anything when either event cannot be built. It runs synchronously and never
    /// checks cancellation, so a posted key-down is always followed by its key-up.
    func press(
        _ keyCode: CGKeyCode,
        flags: CGEventFlags?,
        source: CGEventSource?,
        hold: Duration,
        settle: Duration = .zero
    ) throws(ConstructionFailure) {
        guard let keyDown = makeEvent(source, keyCode, true) else { throw .keyDown }
        guard let keyUp = makeEvent(source, keyCode, false) else { throw .keyUp }
        if let flags {
            keyDown.flags = flags
            keyUp.flags = flags
        }
        tagAndPost(keyDown)
        pause(hold)
        tagAndPost(keyUp)
        if settle > .zero {
            pause(settle)
        }
    }

    private func tagAndPost(_ event: CGEvent) {
        event.setIntegerValueField(.eventSourceUserData, value: Self.syntheticEventTag)
        post(event)
    }
}
