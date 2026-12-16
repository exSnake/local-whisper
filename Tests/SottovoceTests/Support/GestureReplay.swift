import Foundation
@testable import Sottovoce

/// Feeds hotkey callbacks into a `HotkeyGesture`, each one quick step after the previous one,
/// to tell what recording they would leave behind.
struct GestureReplay {
    private static let step: TimeInterval = 0.07

    private var gesture = HotkeyGesture()
    private var time: TimeInterval = 0
    private let modifierOnly: Bool
    /// How many recordings the gesture started.
    private(set) var starts = 0
    /// Whether a recording is running.
    private(set) var isRecording = false

    /// Whether the gesture waits for a moment to pass, so a timer would be pending.
    var hasPendingDeadline: Bool {
        gesture.deadline != nil
    }

    /// `modifierOnly` tells whether the replayed shortcut is made only of modifiers.
    init(modifierOnly: Bool = false) {
        self.modifierOnly = modifierOnly
    }

    mutating func play(_ callbacks: [HotkeyCallbacks.Callback]) {
        for callback in callbacks {
            time += Self.step
            switch callback {
            case .down: apply(gesture.press(at: time, modifierOnly: modifierOnly))
            case .up: apply(gesture.release(at: time).map { [$0] } ?? [])
            case .cancel: apply(gesture.interrupt().map { [$0] } ?? [])
            }
        }
    }

    /// Lets time pass past the chord hold threshold, as the keys stay held.
    mutating func hold() {
        time += 0.5
        apply(gesture.tick(at: time).map { [$0] } ?? [])
    }

    /// Lets the double-tap window pass. Returns whether the next press would start a new recording,
    /// that is whether no recording is left latched or held.
    mutating func letTheTapWindowPass() -> Bool {
        time += 1
        apply(gesture.tick(at: time).map { [$0] } ?? [])
        var probe = gesture
        return probe.press(at: time) == [.start]
    }

    private mutating func apply(_ actions: [HotkeyGesture.Action]) {
        for action in actions {
            switch action {
            case .start:
                starts += 1
                isRecording = true
            case .stopAndTranscribe, .cancel:
                isRecording = false
            }
        }
    }
}
