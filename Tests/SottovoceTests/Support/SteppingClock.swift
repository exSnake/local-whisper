import Synchronization

/// Continuous clock readings that move only when a test advances them.
/// Every reading is announced on `readings`, so a test can wait until the code under test has read the time.
final class SteppingClock: Sendable {
    let readings: AsyncStream<Void>
    private let readingContinuation: AsyncStream<Void>.Continuation
    private let start = ContinuousClock.now
    private let elapsed = Mutex<Duration>(.zero)

    init() {
        (readings, readingContinuation) = AsyncStream.makeStream()
    }

    func advance(by duration: Duration) {
        elapsed.withLock { $0 += duration }
    }

    func now() -> ContinuousClock.Instant {
        readingContinuation.yield()
        return start + elapsed.withLock { $0 }
    }
}
