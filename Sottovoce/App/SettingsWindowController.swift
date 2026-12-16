import AppKit
import SwiftUI

/// Owns the Settings window: shows it on request and brings it back to the front while it is open.
@MainActor
final class SettingsWindowController {
    private let makeWindow: @MainActor () -> any SettingsWindow
    private let activateApp: () -> Void
    private var window: (any SettingsWindow)?

    /// `makeWindow` builds a new window each time Settings opens while no window is visible.
    /// `activateApp` brings the app to the front after the window is shown.
    init(makeWindow: @escaping @MainActor () -> any SettingsWindow, activateApp: @escaping () -> Void) {
        self.makeWindow = makeWindow
        self.activateApp = activateApp
    }

    /// Brings the open Settings window to the front, or shows a new one when none is visible.
    func show() {
        if let window, window.isVisible {
            print("[SettingsWindowController] Bringing existing settings window to front")
            window.bringToFront()
            activateApp()
            return
        }

        print("[SettingsWindowController] Creating new settings window")
        let window = makeWindow()
        window.bringToFront()
        self.window = window
        activateApp()
        print("[SettingsWindowController] Settings window should be visible now")
    }

    /// A centred, resizable Settings window hosting `content`, kept alive after it closes.
    static func makeStandardWindow<Content: View>(content: Content) -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 800, height: 1200),
            styleMask: [.titled, .closable, .resizable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Sottovoce Settings"
        window.minSize = NSSize(width: 600, height: 500)
        window.contentViewController = NSHostingController(rootView: content)
        window.center()
        window.isReleasedWhenClosed = false
        return window
    }
}
