import AppKit
import Synchronization
@testable import Sottovoce

/// Records the calls made on it, and answers every string write with the result given at creation.
final class FakePasteboard: WritablePasteboard, Sendable {
    private let acceptsWrites: Bool
    private let log = Mutex<[String]>([])

    init(acceptsWrites: Bool = true) {
        self.acceptsWrites = acceptsWrites
    }

    /// `"clear"` for each clear and `"set <text>"` for each string write, in order.
    var calls: [String] {
        log.withLock { $0 }
    }

    @discardableResult
    func clearContents() -> Int {
        log.withLock { $0.append("clear") }
        return 0
    }

    func setString(_ string: String, forType dataType: NSPasteboard.PasteboardType) -> Bool {
        log.withLock { $0.append("set \(string)") }
        return acceptsWrites
    }
}
