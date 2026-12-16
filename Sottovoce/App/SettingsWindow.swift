import AppKit

/// A window that Settings is shown in.
@MainActor
protocol SettingsWindow: AnyObject {
    /// Whether the window is on screen.
    var isVisible: Bool { get }
    /// Puts the window in front of the others and makes it key.
    func bringToFront()
}

extension NSWindow: SettingsWindow {
    func bringToFront() {
        makeKeyAndOrderFront(nil)
    }
}
