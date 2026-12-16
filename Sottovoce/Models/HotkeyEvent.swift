import CoreGraphics

/// A key or modifier event from the event tap, reduced to what `HotkeyMatcher` decides on.
struct HotkeyEvent: Equatable {
    let kind: Kind
    let keyCode: UInt16
    /// Whether the key is held down and this press is a repeat.
    let isAutorepeat: Bool
    /// The modifiers held when the event happened, after the change for a flagsChanged event.
    let flags: CGEventFlags
}
