import Foundation

extension HotkeyGesture {
    enum Phase: Equatable {
        case idle
        /// A modifier-only shortcut is down and has not yet been held for `chordHoldThreshold`.
        case arming(since: TimeInterval)
        case holding(since: TimeInterval)
        /// `recording` tells whether the first tap started a recording.
        case awaitingSecondTap(until: TimeInterval, recording: Bool)
        /// The second press of a modifier-only shortcut whose first tap recorded nothing.
        case confirmingSecondTap(since: TimeInterval)
        case latching
        case latched
        case awaitingRelease
        case awaitingStopRelease
    }
}
