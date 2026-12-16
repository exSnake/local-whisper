import Foundation

/// Waits until `condition` holds, failing the wait after `timeout` seconds.
@discardableResult
nonisolated(nonsending) func eventually(timeout: Double = 2, _ condition: () async -> Bool) async -> Bool {
    let deadline = Date().addingTimeInterval(timeout)
    while Date() < deadline {
        if await condition() {
            return true
        }
        try? await Task.sleep(for: .milliseconds(5))
    }
    return await condition()
}
