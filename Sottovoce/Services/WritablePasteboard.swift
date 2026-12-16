import AppKit

/// The part of a pasteboard `ClipboardWriter` writes through. `NSPasteboard` provides it.
protocol WritablePasteboard: AnyObject {
    /// Moves whenever any application takes ownership of the board.
    var changeCount: Int { get }
    @discardableResult func clearContents() -> Int
    func setString(_ string: String, forType dataType: NSPasteboard.PasteboardType) -> Bool
}

extension NSPasteboard: WritablePasteboard {}
