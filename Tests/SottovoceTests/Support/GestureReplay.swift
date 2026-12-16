import Foundation
@testable import Sottovoce

/// Feeds hotkey callbacks into a `HotkeyGesture`, each one quick step after the previous one,
/// to tell what recording they would leave behind.
struct GestureReplay {
    private static let step: TimeInterval = 0.07

    private var gesture = HotkeyGesture()
    private var time: TimeInterval = 0

    mutating func play(_ callbacks: [HotkeyCallbacks.Callback]) {
        for callback in callbacks {
            time += Self.step
            switch callback {
            case .down: _ = gesture.press(at: time)
            case .up: _ = gesture.release(at: time)
            case .cancel: _ = gesture.interrupt()
            }
        }
    }

    /// Lets the double-tap window pass. Returns whether the next press would start a new recording,
    /// that is whether no recording is left latched or held.
    mutating func letTheTapWindowPass() -> Bool {
        time += 1
        _ = gesture.tick(at: time)
        var probe = gesture
        return probe.press(at: time) == [.start]
    }
}
