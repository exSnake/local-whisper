import Foundation

/// A monotonic time source in seconds that only moves when a test sets it.
@MainActor
final class ManualClock {
    var now: TimeInterval = 0
}
