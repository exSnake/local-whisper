import Foundation

/// Turns presses and releases of the hotkey into recording actions.
///
/// - Hold: the press starts recording, the release stops and transcribes.
/// - Double-tap: two quick presses keep recording after the keys are released,
///   and the next press stops and transcribes. For a modifier-only shortcut that press
///   only arms the stop: a clean release transcribes, while another key or modifier
///   pressed meanwhile (reported through `interrupt()`) cancels.
/// - A single quick tap that is not followed by a second one cancels the recording.
///
/// Recording starts on the first press, so holding has no added latency. Times are
/// seconds on any monotonic clock, supplied by the caller, so the type has no timers
/// of its own: whoever drives it calls `tick(at:)` once `deadline` has passed.
struct HotkeyGesture {
    /// What the caller should do with the recording.
    enum Action: Equatable {
        case start
        case stopAndTranscribe
        case cancel
    }
    
    /// A press released within this time is a tap.
    static let tapMaxDuration: TimeInterval = 0.3
    /// After a tap, the second press must come within this time of the release.
    static let doubleTapWindow: TimeInterval = 0.4
    
    private enum Phase: Equatable {
        case idle
        case holding(since: TimeInterval)
        case awaitingSecondTap(until: TimeInterval)
        case latching
        case latched
        case awaitingRelease
        case awaitingStopRelease
    }
    
    private var phase = Phase.idle
    
    /// When the caller must call `tick(at:)`, or `nil` if nothing is pending.
    var deadline: TimeInterval? {
        if case .awaitingSecondTap(let until) = phase {
            return until
        }
        return nil
    }
    
    /// The hotkey went down. Returns the actions to carry out, in order.
    /// `modifierOnly` tells whether the shortcut is made only of modifiers.
    ///
    /// A press after the double-tap window has passed is a new first press even if
    /// `tick(at:)` has not been called yet: the old tap expires first.
    mutating func press(at time: TimeInterval, modifierOnly: Bool = false) -> [Action] {
        let expired = tick(at: time)
        switch phase {
        case .idle, .awaitingRelease:
            phase = .holding(since: time)
            return [expired, .start].compactMap { $0 }
        case .awaitingSecondTap:
            phase = .latching
            return []
        case .latched where modifierOnly:
            phase = .awaitingStopRelease
            return []
        case .latched:
            phase = .awaitingRelease
            return [.stopAndTranscribe]
        case .holding, .latching, .awaitingStopRelease:
            return []
        }
    }
    
    /// The hotkey went up.
    mutating func release(at time: TimeInterval) -> Action? {
        switch phase {
        case .holding(let since) where time - since <= Self.tapMaxDuration:
            phase = .awaitingSecondTap(until: time + Self.doubleTapWindow)
            return nil
        case .holding:
            phase = .idle
            return .stopAndTranscribe
        case .latching:
            phase = .latched
            return nil
        case .awaitingRelease:
            phase = .idle
            return nil
        case .awaitingStopRelease:
            phase = .idle
            return .stopAndTranscribe
        case .idle, .awaitingSecondTap, .latched:
            return nil
        }
    }
    
    /// The held hotkey turned out to be part of another shortcut. No release follows.
    mutating func interrupt() -> Action? {
        switch phase {
        case .holding, .awaitingSecondTap, .latching, .awaitingStopRelease:
            phase = .idle
            return .cancel
        case .awaitingRelease:
            phase = .idle
            return nil
        case .idle, .latched:
            return nil
        }
    }
    
    /// Let time pass: a tap whose second press never came cancels the recording.
    mutating func tick(at time: TimeInterval) -> Action? {
        guard case .awaitingSecondTap(let until) = phase, time >= until else { return nil }
        phase = .idle
        return .cancel
    }
    
    /// A recording started without the hotkey: the next press stops it, as if it were latched.
    mutating func adoptRunningRecording() {
        if phase == .idle {
            phase = .latched
        }
    }
    
    /// Forget the gesture in progress, for when the recording ended without it.
    mutating func reset() {
        phase = .idle
    }
}
