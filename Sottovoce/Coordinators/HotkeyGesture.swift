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
/// A key shortcut starts recording on the first press, so holding has no added latency. A
/// modifier-only shortcut starts once held for `chordHoldThreshold`, so system and app shortcuts
/// that begin with the same modifiers end it (through `interrupt()`) before anything records;
/// its quick taps record from the second press of a double tap. Times are
/// seconds on any monotonic clock, supplied by the caller, so the type has no timers
/// of its own: whoever drives it calls `tick(at:)` once `deadline` has passed.
struct HotkeyGesture {
    /// A press released within this time is a tap.
    static let tapMaxDuration: TimeInterval = 0.3
    /// After a tap, the second press must come within this time of the release.
    static let doubleTapWindow: TimeInterval = 0.4
    /// A modifier-only shortcut held this long starts recording.
    static let chordHoldThreshold: TimeInterval = 0.2
    
    private var phase = Phase.idle
    
    /// When the caller must call `tick(at:)`, or `nil` if nothing is pending.
    var deadline: TimeInterval? {
        switch phase {
        case .arming(let since):
            return since + Self.chordHoldThreshold
        case .awaitingSecondTap(let until, _):
            return until
        default:
            return nil
        }
    }
    
    /// The hotkey went down. Returns the actions to carry out, in order.
    /// `modifierOnly` tells whether the shortcut is made only of modifiers.
    ///
    /// A press after the double-tap window has passed is a new first press even if
    /// `tick(at:)` has not been called yet: the old tap expires first.
    mutating func press(at time: TimeInterval, modifierOnly: Bool = false) -> [Action] {
        let expired = tick(at: time)
        return [expired].compactMap { $0 } + pressActions(at: time, modifierOnly: modifierOnly)
    }

    private mutating func pressActions(at time: TimeInterval, modifierOnly: Bool) -> [Action] {
        switch phase {
        case .idle where modifierOnly, .awaitingRelease where modifierOnly:
            phase = .arming(since: time)
            return []
        case .idle, .awaitingRelease:
            phase = .holding(since: time)
            return [.start]
        case .awaitingSecondTap(_, let recording):
            phase = .latching
            return recording ? [] : [.start]
        case .latched where modifierOnly:
            phase = .awaitingStopRelease
            return []
        case .latched:
            phase = .awaitingRelease
            return [.stopAndTranscribe]
        case .arming, .holding, .latching, .awaitingStopRelease:
            return []
        }
    }
    
    /// The hotkey went up.
    mutating func release(at time: TimeInterval) -> Action? {
        switch phase {
        case .arming:
            phase = .awaitingSecondTap(until: time + Self.doubleTapWindow, recording: false)
            return nil
        case .holding(let since) where time - since <= Self.tapMaxDuration:
            phase = .awaitingSecondTap(until: time + Self.doubleTapWindow, recording: true)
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
        case .holding, .awaitingSecondTap(_, recording: true), .latching, .awaitingStopRelease:
            phase = .idle
            return .cancel
        case .arming, .awaitingSecondTap(_, recording: false), .awaitingRelease:
            phase = .idle
            return nil
        case .idle, .latched:
            return nil
        }
    }
    
    /// Let time pass: a modifier-only shortcut held past its threshold starts recording, and a tap
    /// whose second press never came cancels the recording it started.
    mutating func tick(at time: TimeInterval) -> Action? {
        guard let deadline, time >= deadline else { return nil }
        switch phase {
        case .arming(let since):
            phase = .holding(since: since)
            return .start
        case .awaitingSecondTap(_, let recording):
            phase = .idle
            return recording ? .cancel : nil
        default:
            return nil
        }
    }
    
    /// A recording started without the hotkey: the next press stops it, as if it were latched.
    mutating func adoptRunningRecording() {
        if phase == .idle {
            phase = .latched
        }
    }
    
    /// Forget the gesture in progress, for when the recording ended without it. A modifier-only
    /// shortcut still short of its threshold has recorded nothing, so it is kept.
    mutating func reset() {
        if case .arming = phase { return }
        phase = .idle
    }
}
