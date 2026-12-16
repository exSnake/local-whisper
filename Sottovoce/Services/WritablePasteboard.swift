import AppKit

/// The part of a pasteboard `ClipboardWriter` writes through. `NSPasteboard` provides it.
protocol WritablePasteboard: AnyObject {
    @discardableResult func clearContents() -> Int
    func setString(_ string: String, forType dataType: NSPasteboard.PasteboardType) -> Bool
}

extension NSPasteboard: WritablePasteboard {}
