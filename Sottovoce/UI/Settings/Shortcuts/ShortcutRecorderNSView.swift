import AppKit
import Carbon.HIToolbox

/// Records a shortcut: a key with modifiers, or two or more modifiers pressed and released
/// together without a key. A `nil` key code in `onShortcutRecorded` means modifier-only.
/// While monitoring, `HotkeyManager` is in capture mode; closing the window cancels the recording.
class ShortcutRecorderNSView: NSView {
    var onShortcutRecorded: ((UInt16?, CGEventFlags) -> Void)?
    var onCancel: (() -> Void)?
    nonisolated(unsafe) private var eventMonitor: Any?
    nonisolated(unsafe) private var windowCloseObserver: NSObjectProtocol?
    /// Every modifier held since the last moment no modifier was down.
    private var heldChord: CGEventFlags = []
    private var keyPressedDuringChord = false
    
    override var acceptsFirstResponder: Bool { true }
    override var canBecomeKeyView: Bool { true }
    
    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        
        // Draw recording indicator
        NSColor.controlBackgroundColor.setFill()
        let path = NSBezierPath(roundedRect: bounds, xRadius: 8, yRadius: 8)
        path.fill()
        
        NSColor.systemBlue.setStroke()
        path.lineWidth = 2
        path.stroke()
        
        // Draw text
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
        
        heldChord = []
        keyPressedDuringChord = false
        HotkeyManager.shared.beginShortcutCapture()
        
        // Use local event monitor to capture key events
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { [weak self] event in
            guard let self = self else { return event }
            
            if event.type == .flagsChanged {
                self.recordModifierChord(event)
                return event
            }
            if !self.heldChord.isEmpty {
                self.keyPressedDuringChord = true
            }
            
            // Escape to cancel
            if event.keyCode == UInt16(kVK_Escape) {
                self.onCancel?()
                return nil // Consume the event
            }
            
            let modifiers = Self.chordModifiers(of: event)
            
            // Require at least one modifier (unless it's a function key or Globe key)
            let isFunctionKey = (event.keyCode >= UInt16(kVK_F1) && event.keyCode <= UInt16(kVK_F20))
            let isGlobeKey = (event.keyCode == 63 || event.keyCode == 179)  // Fn or Globe key
            
            if modifiers.isEmpty && !isFunctionKey && !isGlobeKey {
                // Beep to indicate need modifier
                NSSound.beep()
                return nil
            }
            
            self.onShortcutRecorded?(event.keyCode, modifiers)
            return nil // Consume the event
        }
    }
    
    /// Record the modifiers as a shortcut once they are all released, if no key was pressed meanwhile.
    private func recordModifierChord(_ event: NSEvent) {
        let held = Self.chordModifiers(of: event)
        guard held.isEmpty else {
            heldChord.formUnion(held)
            return
        }
        
        let chord = heldChord
        let keyPressed = keyPressedDuringChord
        heldChord = []
        keyPressedDuringChord = false
        if !keyPressed && HotkeyManager.isValidModifierOnlyShortcut(chord) {
            onShortcutRecorded?(nil, chord)
        }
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
        // Handled by event monitor, but keep as fallback
    }
}
