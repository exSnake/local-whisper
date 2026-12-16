/// Stands in for `Task.sleep` with virtual time: a sleep ends when the test advances past its deadline,
/// and ends early with `CancellationError` when its task is cancelled.
@MainActor
final class ManualSleeper {
    private struct Sleeper {
        let id: Int
        let deadline: Duration
        let continuation: CheckedContinuation<Void, Error>
    }

    private(set) var now: Duration = .zero
    private var sleepers: [Sleeper] = []
    private var nextID = 0

    /// The deadlines of the sleeps still waiting, in the order they began.
    var deadlines: [Duration] { sleepers.map(\.deadline) }

    func sleep(for duration: Duration) async throws {
        let id = nextID
        nextID += 1
        let deadline = now + duration
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                self.begin(Sleeper(id: id, deadline: deadline, continuation: continuation))
            }
        } onCancel: { [weak self] in
            Task { @MainActor in self?.cancel(id) }
        }
    }

    /// Moves virtual time forward and ends every sleep whose deadline has come.
    func advance(by duration: Duration) {
        now += duration
        let due = sleepers.filter { $0.deadline <= now }
        sleepers.removeAll { $0.deadline <= now }
        due.forEach { $0.continuation.resume() }
    }

    private func begin(_ sleeper: Sleeper) {
        guard !Task.isCancelled else {
            sleeper.continuation.resume(throwing: CancellationError())
            return
        }
        sleepers.append(sleeper)
    }

    private func cancel(_ id: Int) {
        guard let index = sleepers.firstIndex(where: { $0.id == id }) else { return }
        sleepers.remove(at: index).continuation.resume(throwing: CancellationError())
    }
}
