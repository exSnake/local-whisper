import Foundation

extension HotkeyGesture {
    enum Phase: Equatable {
        case idle
        case holding(since: TimeInterval)
        case awaitingSecondTap(until: TimeInterval)
        case latching
        case latched
        case awaitingRelease
        case awaitingStopRelease
    }
}
