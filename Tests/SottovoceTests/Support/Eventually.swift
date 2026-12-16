import Foundation

/// How long a test waits for something to happen, sized for a runner whose main actor is busy.
let waitLimit: Double = 10

/// Waits until `condition` holds, failing the wait after `timeout` seconds.
@discardableResult
nonisolated(nonsending) func eventually(timeout: Double = waitLimit, _ condition: () async -> Bool) async -> Bool {
    let deadline = Date().addingTimeInterval(timeout)
    while Date() < deadline {
        if await condition() {
            return true
        }
        try? await Task.sleep(for: .milliseconds(5))
    }
    return await condition()
}
