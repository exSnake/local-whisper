@testable import Sottovoce

/// Records the capture calls the shortcut recorder makes, in order.
@MainActor
final class CaptureControlSpy: ShortcutCaptureControl {
    enum Call: Equatable {
        case begin
        case end
    }

    private(set) var calls: [Call] = []

    func beginShortcutCapture() {
        calls.append(.begin)
    }

    func endShortcutCapture() {
        calls.append(.end)
    }
}
