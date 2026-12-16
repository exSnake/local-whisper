import Synchronization

/// Collects the lines written to a diagnostic sink, from any isolation.
final class LineSink: Sendable {
    private let lines = Mutex<[String]>([])

    var all: [String] {
        lines.withLock { $0 }
    }

    func write(_ line: String) {
        lines.withLock { $0.append(line) }
    }
}
