import Foundation

/// Answers a pending quit once: when the work to finish before quitting returns, or when `limit` has passed,
/// whichever comes first. Work still running at the limit is left running and never awaited.
@MainActor
final class QuitGate {
    private let limit: Duration
    private let sleep: @Sendable (Duration) async throws -> Void
    private var reply: (@MainActor () -> Void)?
    private var deadline: Task<Void, Never>?

    init(limit: Duration, sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }) {
        self.limit = limit
        self.sleep = sleep
    }

    /// Starts `work` and calls `reply` on the main actor exactly once, at whichever end comes first.
    func run(_ work: @escaping @Sendable () async -> Void, then reply: @escaping @MainActor () -> Void) {
        self.reply = reply
        deadline = Task { [limit, sleep] in
            guard (try? await sleep(limit)) != nil else { return }
            self.answer()
        }
        Task {
            await work()
            self.answer()
        }
    }

    private func answer() {
        deadline?.cancel()
        let reply = reply
        self.reply = nil
        reply?()
    }
}
