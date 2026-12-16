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

    /// A centred, resizable Settings window hosting `content`, kept alive after it closes. The content
    /// extends under the title bar and sets the window title.
    static func makeStandardWindow<Content: View>(content: Content) -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: SettingsMetrics.windowWidth, height: SettingsMetrics.windowHeight),
            styleMask: [.titled, .closable, .resizable, .miniaturizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.minSize = NSSize(width: SettingsMetrics.minWidth, height: SettingsMetrics.minHeight)
        window.titlebarAppearsTransparent = true
        window.toolbarStyle = .unified
        let host = NSHostingController(rootView: content)
        host.sceneBridgingOptions = [.title, .toolbars]
        host.sizingOptions = []
        window.contentViewController = host
        window.setContentSize(NSSize(width: SettingsMetrics.windowWidth, height: SettingsMetrics.windowHeight))
        window.center()
        window.isReleasedWhenClosed = false
        return window
    }
}
