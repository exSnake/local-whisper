import Foundation
import Testing

/// Holds the first caller of `pass()` until `open()`, so a test can act while a fake is mid-call.
/// Later callers go straight through, so an unexpected extra call shows up in the call log at once.
/// A caller still held after `holdLimit` seconds is let go and the test records a failure.
actor Gate {
    private let holdLimit: Double
    private var isOpen = false
    private var arrivals = 0
    private var held: CheckedContinuation<Void, Never>?
    private var arrivalWaiters: [UUID: CheckedContinuation<Bool, Never>] = [:]

    init(holdLimit: Double = waitLimit * 2) {
        self.holdLimit = holdLimit
    }

    func pass() async {
        arrivals += 1
        arrivalWaiters.values.forEach { $0.resume(returning: true) }
        arrivalWaiters.removeAll()
        guard !isOpen, arrivals == 1 else { return }
        let limit = holdLimit
        Task {
            try? await Task.sleep(for: .seconds(limit))
            self.releaseForgottenCaller()
        }
        await withCheckedContinuation { held = $0 }
    }

    /// Whether some caller reached `pass()` within `timeout` seconds.
    func waitForArrival(timeout: Double = waitLimit) async -> Bool {
        guard arrivals == 0 else { return true }
        let id = UUID()
        return await withCheckedContinuation { continuation in
            arrivalWaiters[id] = continuation
            Task {
                try? await Task.sleep(for: .seconds(timeout))
                self.expire(id)
            }
        }
    }

    func open() {
        isOpen = true
        held?.resume()
        held = nil
    }

    private func releaseForgottenCaller() {
        guard let held else { return }
        Issue.record("A call was held at a gate for \(holdLimit) seconds and never let through")
        self.held = nil
        held.resume()
    }

    private func expire(_ id: UUID) {
        arrivalWaiters.removeValue(forKey: id)?.resume(returning: false)
    }
}
