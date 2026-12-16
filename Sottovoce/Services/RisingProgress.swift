import Synchronization

/// Turns progress reports that restart for each component of a load into one rising series that stays below
/// `ceiling` until the caller reports completion itself. A value is passed on only when it rises by at least `step`
/// over the last one passed on. Safe to call from any thread: values are compared and passed on under one lock,
/// so they arrive in rising order.
final class RisingProgress: Sendable {
    private let step: Double
    private let ceiling: Double
    private let lastPassed = Mutex<Double?>(nil)

    init(step: Double, ceiling: Double) {
        self.step = step
        self.ceiling = ceiling
    }

    /// Passes `value`, capped at the ceiling, to `pass` when it rises enough over the last value passed on.
    func report(_ value: Double, to pass: (Double) -> Void) {
        lastPassed.withLock { last in
            let capped = min(value, ceiling)
            if let last, capped - last < step {
                return
            }
            last = capped
            pass(capped)
        }
    }
}
