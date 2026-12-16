import CoreGraphics

extension ShortcutCapture {
    /// A key event reduced to what the recorder decides on. Modifiers are limited to
    /// Control, Option, Shift and Command.
    enum Input: Equatable {
        /// The modifiers held after a modifier key went down or up.
        case modifiersChanged(CGEventFlags)
        /// A key went down while `modifiers` were held.
        case keyDown(keyCode: UInt16, modifiers: CGEventFlags)
    }
}
