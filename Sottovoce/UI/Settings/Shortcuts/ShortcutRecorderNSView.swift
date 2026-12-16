import AppKit

/// Records a shortcut through a `ShortcutRecordingSession`: a key with modifiers, or two or more
/// modifiers pressed and released together without a key. A `nil` key code in `onShortcutRecorded`
/// means modifier-only. Closing the window cancels the recording.
///
/// Removing the view from its window ends the recording. Call `tearDown()` before releasing the
/// view; `ShortcutRecorderField` does so when SwiftUI dismantles it.
final class ShortcutRecorderNSView: NSView {
    var onShortcutRecorded: ((UInt16?, CGEventFlags) -> Void)?
    var onCancel: (() -> Void)?
    private let session: ShortcutRecordingSession
    private var isTornDown = false

    /// `session` records the shortcut and is owned by the view from here on.
    init(session: ShortcutRecordingSession) {
        self.session = session
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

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
    
    /// Starts recording, unless the view was torn down.
    func startMonitoring() {
        guard !isTornDown else { return }
        session.start { [weak self] decision in self?.act(on: decision) }
    }

    /// Ends the recording in progress, if any.
    func stopMonitoring() {
        session.stop()
    }

    /// Ends the recording for good: later `startMonitoring()` calls do nothing.
    func tearDown() {
        stopMonitoring()
        isTornDown = true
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

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        super.viewWillMove(toWindow: newWindow)
        NotificationCenter.default.removeObserver(self, name: NSWindow.willCloseNotification, object: nil)
        if newWindow == nil {
            stopMonitoring()
        }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard let window else { return }
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(windowWillClose(_:)),
            name: NSWindow.willCloseNotification,
            object: window
        )
    }

    /// Closing the window cancels a recording in progress.
    @objc func windowWillClose(_ notification: Notification) {
        guard session.isActive else { return }
        stopMonitoring()
        onCancel?()
    }

    override func keyDown(with event: NSEvent) {
        // The local monitor records keys; overriding keeps unhandled ones from beeping.
    }
}
