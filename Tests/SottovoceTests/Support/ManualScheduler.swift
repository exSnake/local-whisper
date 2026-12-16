import Foundation

/// Holds the work a `HotkeyGestureController` schedules and runs it only when a test says so.
@MainActor
final class ManualScheduler {
    private var pending: [DispatchWorkItem] = []

    /// Whether work is scheduled and not cancelled.
    var hasPendingWork: Bool {
        pending.contains { !$0.isCancelled }
    }

    func schedule(after _: TimeInterval, _ work: DispatchWorkItem) {
        pending.append(work)
    }

    /// Runs the work scheduled so far that is not cancelled, including work it schedules in turn.
    func runPending() {
        while let work = pending.first {
            pending.removeFirst()
            if !work.isCancelled { work.perform() }
        }
    }
}
