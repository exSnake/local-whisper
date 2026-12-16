import AppKit
import Synchronization
@testable import Sottovoce

/// Records the calls made on it, and answers every string write with the result given at creation.
/// Its change count moves on every clear, like `NSPasteboard`'s.
final class FakePasteboard: WritablePasteboard, Sendable {
    private struct Record {
        var calls: [String] = []
        var changeCount = 0
    }

    private let acceptsWrites: Bool
    private let record = Mutex(Record())

    init(acceptsWrites: Bool = true) {
        self.acceptsWrites = acceptsWrites
    }

    /// `"clear"` for each clear and `"set <text>"` for each string write, in order.
    var calls: [String] {
        record.withLock { $0.calls }
    }

    var changeCount: Int {
        record.withLock { $0.changeCount }
    }

    /// Moves the change count as another application writing the board would.
    func changeExternally() {
        record.withLock { $0.changeCount += 1 }
    }

    @discardableResult
    func clearContents() -> Int {
        record.withLock {
            $0.calls.append("clear")
            $0.changeCount += 1
            return $0.changeCount
        }
    }

    func setString(_ string: String, forType dataType: NSPasteboard.PasteboardType) -> Bool {
        record.withLock { $0.calls.append("set \(string)") }
        return acceptsWrites
    }
}
