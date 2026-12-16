import Foundation
import AppKit
import os.log

private let hotkeyLogger = Logger(subsystem: "com.exsnake.sottovoce", category: "HotkeyManager")

/// Turns the events of an `EventTap` and the modifiers seen by an `FnMonitor` into `HotkeyMatcher`
/// inputs and reports the hotkey through `onKeyDown`, `onKeyUp` and `onCancel`.
///
/// Main actor only: the tap is installed on the main run loop and the Fn monitors run on the main
/// thread. Whether a tap event is consumed is decided synchronously; callbacks run later on the main
/// queue and never after the manager is released. Call `stop()` before releasing a started manager:
/// the tap callback holds an unretained pointer to its `EventTap` and the monitors stay installed.
@MainActor
final class HotkeyManager: ShortcutCaptureControl {
    /// The shortcut in use, `Shortcut.default` until one is set or loaded.
    var shortcut: Shortcut { matcher.shortcut }

    /// The key of the shortcut, or `nil` for a shortcut made only of modifiers.
    var keyCode: UInt16? { shortcut.keyCode }
    var modifiers: CGEventFlags { shortcut.modifiers }

    var onKeyDown: (() -> Void)?
    var onKeyUp: (() -> Void)?
    /// Called instead of `onKeyUp` when a held modifier-only shortcut turns out to be
    /// the start of another shortcut, or a held hotkey is interrupted by a shortcut capture or a new shortcut.
    var onCancel: (() -> Void)?

    private var matcher = HotkeyMatcher(shortcut: .default)
    private let store: ShortcutStore
    private let formatter: ShortcutFormatter
    private let modifierFlags: () -> CGEventFlags
    private let eventTap: EventTap
    private let fnMonitor: FnMonitor
    private var tapLocation: CGEventTapLocation?

    /// `store` holds the saved shortcut, `formatter` writes `shortcutString` and `modifierFlags`
    /// reads the modifiers held on the keyboard when a shortcut capture ends. `eventTap` and
    /// `fnMonitor` are owned by the manager from here on.
    init(
        store: ShortcutStore = ShortcutStore(),
        formatter: ShortcutFormatter = ShortcutFormatter(),
        modifierFlags: @escaping () -> CGEventFlags = { CGEventSource.flagsState(.combinedSessionState) },
        eventTap: EventTap = EventTap(),
        fnMonitor: FnMonitor = FnMonitor()
    ) {
        self.store = store
        self.formatter = formatter
        self.modifierFlags = modifierFlags
        self.eventTap = eventTap
        self.fnMonitor = fnMonitor
    }

    /// Whether the event tap is installed, so the hotkey is heard.
    var isMonitoring: Bool { eventTap.isInstalled }

    /// Start monitoring for the global hotkey. Needs the Accessibility permission. The Fn/Globe key
    /// monitors start only with a HID-level tap. Returns whether the hotkey is monitored afterwards,
    /// which is true when it already was.
    @discardableResult
    func start() -> Bool {
        let location = eventTap.install(
            handler: { [weak self] event in self?.handleEvent(event) ?? false },
            onReset: { [weak self] in self?.resetHeldState() }
        )
        if let location {
            tapLocation = location
            startFnKeyMonitor()
        }
        return isMonitoring
    }

    /// Watch flagsChanged events for the Globe/Fn key, both while another app is active and while this one is.
    private func startFnKeyMonitor() {
        guard tapLocation == .cghidEventTap, shortcut.usesGlobeKey else { return }
        fnMonitor.start { [weak self] modifierFlags in
            self?.handleFnKeyFlags(modifierFlags)
        }
    }

    /// Handle the modifiers of a flagsChanged event seen by the Fn/Globe key monitors.
    func handleFnKeyFlags(_ modifierFlags: NSEvent.ModifierFlags) {
        let otherModifiers: NSEvent.ModifierFlags = [.shift, .control, .option, .command]
        guard let callback = matcher.handleFnMonitor(
            fnPressed: modifierFlags.contains(.function),
            otherModifiersHeld: !modifierFlags.intersection(otherModifiers).isEmpty
        ) else { return }

        if callback == .down {
            print("[HotkeyManager] Globe/Fn key DOWN - starting recording")
        } else {
            print("[HotkeyManager] Globe/Fn key UP - stopping recording")
        }
        dispatch(callback)
    }

    /// Stop monitoring. A held key or Globe hotkey is forgotten without a report; a modifier-only
    /// one held or just tapped is reported cancelled, after any callback already queued.
    func stop() {
        eventTap.remove()
        tapLocation = nil
        fnMonitor.stop()
        if let callback = matcher.stop() {
            dispatch(callback)
        }
        print("[HotkeyManager] Stopped monitoring")
    }

    /// Stop acting on the hotkey while a new shortcut is being recorded: no event is consumed
    /// and no callback fires, so the recorder sees every key. A hotkey held at this moment is cancelled.
    func beginShortcutCapture() {
        if let callback = matcher.beginCapture() {
            dispatch(callback)
        }
    }

    /// Act on the hotkey again after `beginShortcutCapture()`. Modifiers still held then block a
    /// modifier-only shortcut until they are released.
    func endShortcutCapture() {
        matcher.endCapture(heldModifiers: modifierFlags())
    }

    /// Drop any held-hotkey state after the tap was disabled, since events may have been missed.
    /// A held hotkey is reported released.
    func resetHeldState() {
        if let callback = matcher.resetHeldState() {
            dispatch(callback)
        }
    }

    /// Handle a tap event. Returns whether the event must be consumed.
    func handleEvent(_ event: CGEvent) -> Bool {
        let keyCode = UInt16(event.getIntegerValueField(.keyboardEventKeycode))
        let flags = event.flags
        if !matcher.isCapturing {
            logTapEvent(event.type, keyCode: keyCode, flags: flags)
        }
        guard let kind = Self.kind(of: event.type) else { return false }

        let outcome = matcher.handle(HotkeyEvent(
            kind: kind,
            keyCode: keyCode,
            isAutorepeat: event.getIntegerValueField(.keyboardEventAutorepeat) != 0,
            flags: flags
        ))
        if let transition = outcome.transition {
            report(transition)
        }
        return outcome.consumed
    }

    private static func kind(of type: CGEventType) -> HotkeyEvent.Kind? {
        switch type {
        case .keyDown: return .keyDown
        case .keyUp: return .keyUp
        case .flagsChanged: return .flagsChanged
        default: return nil
        }
    }

    private func logTapEvent(_ type: CGEventType, keyCode: UInt16, flags: CGEventFlags) {
        if Shortcut.isGlobeKey(keyCode) || flags.contains(.maskSecondaryFn) {
            NSLog("[HotkeyManager] Fn/Globe key detected - keyCode: %d, flags: %llu", keyCode, flags.rawValue)
        }
        guard type == .flagsChanged && shortcut.keyCode != nil else { return }
        let logMsg = "[HotkeyManager] Flags changed: rawValue=\(flags.rawValue), keyCode=\(keyCode), hasFn=\(flags.contains(.maskSecondaryFn))"
        print(logMsg)
        NSLog("%@", logMsg)
        hotkeyLogger.debug("Flags changed: \(flags.rawValue), keyCode: \(keyCode)")
    }

    private func report(_ transition: HotkeyMatcher.Transition) {
        logTransition(transition)
        switch transition {
        case .keyPressed:
            DispatchQueue.main.async { [weak self] in
                hotkeyLogger.info("Calling onKeyDown callback")
                self?.onKeyDown?()
            }
        case .keyReleased:
            DispatchQueue.main.async { [weak self] in
                hotkeyLogger.info("Calling onKeyUp callback")
                self?.onKeyUp?()
            }
        default:
            dispatch(transition.callback)
        }
    }

    private func logTransition(_ transition: HotkeyMatcher.Transition) {
        switch transition {
        case .keyPressed:
            hotkeyLogger.info("Hotkey DOWN detected!")
        case .keyReleased:
            hotkeyLogger.info("Hotkey UP detected!")
        case .keyModifiersReleased:
            break
        case .globePressed:
            hotkeyLogger.info("Globe/Fn key DOWN detected via flagsChanged!")
        case .globeReleased:
            hotkeyLogger.info("Globe/Fn key UP detected via flagsChanged!")
        case .globeModifiersReleased:
            break
        case .globeCancelledByModifier:
            hotkeyLogger.info("Globe/Fn hotkey CANCELLED by an extra modifier")
        case .chordPressed:
            hotkeyLogger.info("Modifier-only hotkey DOWN detected!")
        case .chordReleased:
            hotkeyLogger.info("Modifier-only hotkey UP detected!")
        case .chordCancelledByKey:
            hotkeyLogger.info("Modifier-only hotkey CANCELLED by a key press")
        case .chordCancelledByModifier:
            hotkeyLogger.info("Modifier-only hotkey CANCELLED by an extra modifier")
        case .chordTapInterruptedByKey:
            hotkeyLogger.info("Modifier-only hotkey tap forgotten after a key press")
        }
    }

    private func dispatch(_ callback: HotkeyMatcher.Callback) {
        DispatchQueue.main.async { [weak self] in
            switch callback {
            case .down: self?.onKeyDown?()
            case .up: self?.onKeyUp?()
            case .cancel: self?.onCancel?()
            }
        }
    }

    /// Update the hotkey. Pass a `nil` key code for a modifier-only shortcut; one with fewer
    /// than two modifiers is rejected. A hotkey held at this moment is cancelled.
    func setHotkey(keyCode: UInt16?, modifiers: CGEventFlags) {
        let newShortcut = Shortcut(keyCode: keyCode, modifiers: modifiers)
        guard newShortcut.isValid else {
            hotkeyLogger.warning("Rejected a modifier-only hotkey with fewer than two modifiers")
            return
        }
        let wasGlobeKey = shortcut.usesGlobeKey

        if let callback = matcher.rebind(to: newShortcut) {
            dispatch(callback)
        }
        store.save(newShortcut)

        if wasGlobeKey != newShortcut.usesGlobeKey {
            fnMonitor.stop()
            startFnKeyMonitor()
        }

        hotkeyLogger.info("Hotkey updated to: \(self.shortcutString)")
    }

    /// Replace the shortcut with the one saved in the store.
    func loadSavedHotkey() {
        matcher.shortcut = store.load(over: shortcut)
    }

    /// The shortcut as shown to the user, such as `⌃⇧Space`.
    var shortcutString: String {
        formatter.string(for: shortcut)
    }
}
