import AppKit

/// Stands in for the recorder's local event monitor: handlers are kept under numbered tokens and
/// stay callable after removal, so a test can deliver an event to a monitor that is gone.
@MainActor
final class FakeLocalMonitor {
    private(set) var handlers: [Int: (NSEvent) -> NSEvent?] = [:]
    private(set) var removed: [Int] = []

    func add(_ handler: @escaping (NSEvent) -> NSEvent?) -> Any? {
        let token = handlers.count + 1
        handlers[token] = handler
        return token
    }

    func remove(_ token: Any) {
        removed.append(token as! Int)
    }

    var live: Set<Int> {
        Set(handlers.keys).subtracting(removed)
    }

    /// The handler added last, removed or not.
    var lastHandler: ((NSEvent) -> NSEvent?)? {
        handlers.keys.max().flatMap { handlers[$0] }
    }
}
