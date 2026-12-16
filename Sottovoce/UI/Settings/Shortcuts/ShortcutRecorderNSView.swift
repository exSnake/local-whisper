import AppKit

/// Records a shortcut: a key with modifiers, or two or more modifiers pressed and released
/// together without a key. A `nil` key code in `onShortcutRecorded` means modifier-only.
/// While monitoring, `HotkeyManager` is in capture mode; closing the window cancels the recording.
class ShortcutRecorderNSView: NSView {
    var onShortcutRecorded: ((UInt16?, CGEventFlags) -> Void)?
    var onCancel: (() -> Void)?
    nonisolated(unsafe) private var eventMonitor: Any?
    nonisolated(unsafe) private var windowCloseObserver: NSObjectProtocol?
    private var capture = ShortcutCapture()
    
    override var acceptsFirstResponder: Bool { true }
    override var canBecomeKeyView: Bool { true }
    
    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        
        NSColor.controlBackgroundColor.setFill()
        let path = NSBezierPath(roundedRect: bounds, xRadius: 8, yRadius: 8)
        path.fill()
        
        NSColor.systemBlue.setStroke()
        path.lineWidth = 2
        path.stroke()
        
        let text = "Type your shortcut..."
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 13, weight: .medium),
            .foregroundColor: NSColor.secondaryLabelColor
        ]
        let size = text.size(withAttributes: attributes)
        let point = NSPoint(
            x: (bounds.width - size.width) / 2,
            y: (bounds.height - size.height) / 2
        )
        text.draw(at: point, withAttributes: attributes)
    }
    
    override var intrinsicContentSize: NSSize {
        NSSize(width: 180, height: 32)
    }
    
    func startMonitoring() {
        guard eventMonitor == nil else { return }
        
        capture = ShortcutCapture()
        HotkeyManager.shared.beginShortcutCapture()
        
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { [weak self] event in
            guard let self else { return event }
            self.act(on: self.capture.handle(Self.captureInput(of: event)))
            return event.type == .flagsChanged ? event : nil
        }
    }
    
    private func act(on decision: ShortcutCapture.Decision) {
        switch decision {
        case .pass:
            break
        case .beep:
            NSSound.beep()
        case .cancel:
            onCancel?()
        case .accept(let shortcut):
            onShortcutRecorded?(shortcut.keyCode, shortcut.modifiers)
        }
    }
    
    private static func captureInput(of event: NSEvent) -> ShortcutCapture.Input {
        let modifiers = chordModifiers(of: event)
        if event.type == .flagsChanged {
            return .modifiersChanged(modifiers)
        }
        return .keyDown(keyCode: event.keyCode, modifiers: modifiers)
    }
    
    private static func chordModifiers(of event: NSEvent) -> CGEventFlags {
        var modifiers: CGEventFlags = []
        if event.modifierFlags.contains(.control) {
            modifiers.insert(.maskControl)
        }
        if event.modifierFlags.contains(.option) {
            modifiers.insert(.maskAlternate)
        }
        if event.modifierFlags.contains(.shift) {
            modifiers.insert(.maskShift)
        }
        if event.modifierFlags.contains(.command) {
            modifiers.insert(.maskCommand)
        }
        return modifiers
    }
    
    nonisolated func stopMonitoring() {
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
            HotkeyManager.shared.endShortcutCapture()
        }
    }
    
    override func viewWillMove(toWindow newWindow: NSWindow?) {
        super.viewWillMove(toWindow: newWindow)
        if let observer = windowCloseObserver {
            NotificationCenter.default.removeObserver(observer)
            windowCloseObserver = nil
        }
        if newWindow == nil {
            stopMonitoring()
        }
    }
    
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard let window else { return }
        windowCloseObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.willCloseNotification,
            object: window,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.eventMonitor != nil else { return }
                self.stopMonitoring()
                self.onCancel?()
            }
        }
    }
    
    deinit {
        stopMonitoring()
        if let observer = windowCloseObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }
    
    override func keyDown(with event: NSEvent) {
        // The local monitor records keys; overriding keeps unhandled ones from beeping.
    }
}
