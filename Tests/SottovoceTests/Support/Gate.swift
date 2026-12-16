import Foundation

/// Holds callers of `pass()` until `open()`, so a test can act while a fake is mid-call.
actor Gate {
    private var isOpen = false
    private var arrivals = 0
    private var held: [CheckedContinuation<Void, Never>] = []
    private var arrivalWaiters: [UUID: CheckedContinuation<Bool, Never>] = [:]

    func pass() async {
        arrivals += 1
        arrivalWaiters.values.forEach { $0.resume(returning: true) }
        arrivalWaiters.removeAll()
        guard !isOpen else { return }
        await withCheckedContinuation { held.append($0) }
    }

    /// Whether some caller reached `pass()` within `timeout` seconds.
    func waitForArrival(timeout: Double = 2) async -> Bool {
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
        held.forEach { $0.resume() }
        held.removeAll()
    }

    private func expire(_ id: UUID) {
        arrivalWaiters.removeValue(forKey: id)?.resume(returning: false)
    }
}
