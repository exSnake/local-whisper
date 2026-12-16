import Foundation
@testable import Sottovoce

/// Records the callbacks a `HotkeyManager` fires, in order.
@MainActor
final class HotkeyCallbacks {
    enum Callback: Equatable {
        case down
        case up
        case cancel
    }

    private(set) var received: [Callback] = []

    init(observing manager: HotkeyManager) {
        manager.onKeyDown = { [weak self] in MainActor.assumeIsolated { self?.received.append(.down) } }
        manager.onKeyUp = { [weak self] in MainActor.assumeIsolated { self?.received.append(.up) } }
        manager.onCancel = { [weak self] in MainActor.assumeIsolated { self?.received.append(.cancel) } }
    }

    /// The callbacks fired so far, once those already queued on the main queue have run.
    func settled() async -> [Callback] {
        await withCheckedContinuation { continuation in
            DispatchQueue.main.async { continuation.resume() }
        }
        return received
    }
}
