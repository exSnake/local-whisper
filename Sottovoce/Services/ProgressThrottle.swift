import Synchronization

/// Admits a progress value when it moved by at least `step` from the last admitted one, so a reporter that
/// calls many times a second does not flood its consumer. Safe to call from any thread.
final class ProgressThrottle: Sendable {
    private let step: Double
    private let lastAdmitted = Mutex<Double?>(nil)

    init(step: Double) {
        self.step = step
    }

    /// Whether `value` should be passed on. An admitted value becomes the reference for the next ones.
    func admits(_ value: Double) -> Bool {
        lastAdmitted.withLock { last in
            if let last, abs(value - last) < step {
                return false
            }
            last = value
            return true
        }
    }
}
