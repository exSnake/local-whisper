import AppKit

/// Records one new shortcut at a time: while active it keeps the hotkey in capture mode and a local
/// monitor for keyDown and flagsChanged events, and turns each event into a `ShortcutCapture.Decision`.
/// Modifier events continue to the app; key events are consumed.
///
/// `start` begins the capture and installs the monitor, `stop` removes the monitor and ends the
/// capture, each once per recording. No decision is reported after `stop`. Main actor only; call
/// `stop` before releasing an active session.
@MainActor
final class ShortcutRecordingSession {
    /// Adds a local keyDown and flagsChanged monitor and returns its token. The handler returns the event to deliver.
    typealias AddMonitor = (@escaping (NSEvent) -> NSEvent?) -> Any?

    private let capture: any ShortcutCaptureControl
    private let addMonitor: AddMonitor
    private let removeMonitor: (Any) -> Void
    private var monitor: Any?
    private var recorder = ShortcutCapture()

    /// `capture` is the hotkey to put aside; `addMonitor` and `removeMonitor` install and remove the event monitor.
    init(
        capture: any ShortcutCaptureControl,
        addMonitor: @escaping AddMonitor = { NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged], handler: $0) },
        removeMonitor: @escaping (Any) -> Void = { NSEvent.removeMonitor($0) }
    ) {
        self.capture = capture
        self.addMonitor = addMonitor
        self.removeMonitor = removeMonitor
    }

    /// Whether a recording is in progress.
    var isActive: Bool { monitor != nil }

    /// Starts recording from a clean state and reports each decision to `onDecision` until `stop()`.
    /// Does nothing while a recording is in progress.
    func start(onDecision: @escaping (ShortcutCapture.Decision) -> Void) {
        guard monitor == nil else { return }

        recorder = ShortcutCapture()
        capture.beginShortcutCapture()

        monitor = addMonitor { [weak self] event in
            guard let self, self.isActive else { return event }
            onDecision(self.recorder.handle(Self.input(of: event)))
            return event.type == .flagsChanged ? event : nil
        }
    }

    /// Ends the recording in progress. Does nothing when none is.
    func stop() {
        guard let monitor else { return }
        removeMonitor(monitor)
        self.monitor = nil
        capture.endShortcutCapture()
    }

    private static func input(of event: NSEvent) -> ShortcutCapture.Input {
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
}
