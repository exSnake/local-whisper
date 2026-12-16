import AppKit
import Synchronization
@testable import Sottovoce

/// Records the calls made on it, and answers every string write with the result given at creation.
/// Its change count moves on every clear, like `NSPasteboard`'s. When `overwrittenAfterEachString` is set, another
/// writer takes the board right after each accepted string, before the writer can read the change count.
final class FakePasteboard: WritablePasteboard, Sendable {
    private struct Record {
        var calls: [String] = []
        var changeCount = 0
    }

    private let acceptsWrites: Bool
    private let overwrittenAfterEachString: Bool
    private let record = Mutex(Record())

    init(acceptsWrites: Bool = true, overwrittenAfterEachString: Bool = false) {
        self.acceptsWrites = acceptsWrites
        self.overwrittenAfterEachString = overwrittenAfterEachString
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
        record.withLock {
            $0.calls.append("set \(string)")
            if acceptsWrites && overwrittenAfterEachString {
                $0.changeCount += 1
            }
        }
        return acceptsWrites
    }
}
