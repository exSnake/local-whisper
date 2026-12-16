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
/// A key shortcut starts recording on its first press, so holding has no added latency.
///
/// A modifier-only shortcut records nothing until its intent is clear, so system and app shortcuts
/// that begin with the same modifiers never mute or record. Its states, before anything records:
/// - `arming`: the first press. Held for `chordHoldThreshold`, it starts recording (`holding`);
///   released earlier, it is a tap (`awaitingSecondTap`, nothing recorded); interrupted, it is forgotten.
/// - `awaitingSecondTap` with nothing recorded: a press within `doubleTapWindow` is provisional
///   (`confirmingSecondTap`); the window passing or an interruption forgets the tap.
/// - `confirmingSecondTap`: a clean release, or holding it for `chordHoldThreshold`, starts
///   recording and latches it; an interruption forgets it.
/// The caller reports an interruption for any other input while one of these states is pending,
/// as `HotkeyMatcher` defines it, so a tap is only ever followed by the same shortcut.
///
/// Times are seconds on any monotonic clock, supplied by the caller, so the type has no timers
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
        case .arming(let since), .confirmingSecondTap(let since):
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
    /// A press after a pending deadline has passed acts as if `tick(at:)` had been called first.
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
        case .awaitingSecondTap(_, recording: true):
            phase = .latching
            return []
        case .awaitingSecondTap(_, recording: false):
            phase = .confirmingSecondTap(since: time)
            return []
        case .latched where modifierOnly:
            phase = .awaitingStopRelease
            return []
        case .latched:
            phase = .awaitingRelease
            return [.stopAndTranscribe]
        case .arming, .holding, .confirmingSecondTap, .latching, .awaitingStopRelease:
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
        case .confirmingSecondTap:
            phase = .latched
            return .start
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

    /// The held hotkey turned out to be part of another shortcut, a key was pressed between two
    /// taps, or the hotkey stopped being followed. No release follows.
    mutating func interrupt() -> Action? {
        switch phase {
        case .holding, .awaitingSecondTap(_, recording: true), .latching, .awaitingStopRelease:
            phase = .idle
            return .cancel
        case .arming, .awaitingSecondTap(_, recording: false), .confirmingSecondTap, .awaitingRelease:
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
        case .confirmingSecondTap:
            phase = .latching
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
    /// gesture that has recorded nothing yet is kept.
    mutating func reset() {
        switch phase {
        case .arming, .awaitingSecondTap(_, recording: false), .confirmingSecondTap:
            return
        default:
            phase = .idle
        }
    }
}
