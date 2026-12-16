import Foundation
import AppKit
import ObjectiveC
import os.log

private let hotkeyLogger = Logger(subsystem: "com.exsnake.sottovoce", category: "HotkeyManager")

/// Owns the global event tap and the Fn/Globe key monitors, turns their events into
/// `HotkeyMatcher` inputs and reports the hotkey through `onKeyDown`, `onKeyUp` and `onCancel`.
///
/// Whether a tap event is consumed is decided synchronously; callbacks run later on the main queue.
final class HotkeyManager: @unchecked Sendable {
    static let shared = HotkeyManager()

    /// The shortcut in use, `Shortcut.default` until one is set or loaded.
    var shortcut: Shortcut { matcher.shortcut }

    /// The key of the shortcut, or `nil` for a shortcut made only of modifiers.
    var keyCode: UInt16? { shortcut.keyCode }
    var modifiers: CGEventFlags { shortcut.modifiers }

    fileprivate var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var fnKeyMonitor: Any?

    var onKeyDown: (() -> Void)?
    var onKeyUp: (() -> Void)?
    /// Called instead of `onKeyUp` when a held modifier-only shortcut turns out to be
    /// the start of another shortcut, or a held hotkey is interrupted by a shortcut capture.
    var onCancel: (() -> Void)?

    private var matcher = HotkeyMatcher(shortcut: .default)
    private let store: ShortcutStore
    private let formatter: ShortcutFormatter
    private let modifierFlags: () -> CGEventFlags
    private let isTrusted: () -> Bool
    private let createTap: (CGEventTapLocation, CGEventMask, CGEventTapCallBack, UnsafeMutableRawPointer?) -> CFMachPort?
    fileprivate let enableTap: (CFMachPort, Bool) -> Void
    private let addGlobalMonitor: (@escaping (NSEvent) -> Void) -> Any?
    private let addLocalMonitor: (@escaping (NSEvent) -> NSEvent?) -> Any?
    private let removeMonitor: (Any) -> Void

    /// `store` holds the saved shortcut, `formatter` writes `shortcutString` and `modifierFlags`
    /// reads the modifiers held on the keyboard when a shortcut capture ends. The remaining
    /// functions reach the system: Accessibility trust, tap creation at a location with the
    /// head-insert default options, tap enabling, and the flagsChanged event monitors.
    init(
        store: ShortcutStore = ShortcutStore(),
        formatter: ShortcutFormatter = ShortcutFormatter(),
        modifierFlags: @escaping () -> CGEventFlags = { CGEventSource.flagsState(.combinedSessionState) },
        isTrusted: @escaping () -> Bool = { AXIsProcessTrusted() },
        createTap: @escaping (CGEventTapLocation, CGEventMask, CGEventTapCallBack, UnsafeMutableRawPointer?) -> CFMachPort? = {
            CGEvent.tapCreate(tap: $0, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: $1, callback: $2, userInfo: $3)
        },
        enableTap: @escaping (CFMachPort, Bool) -> Void = { CGEvent.tapEnable(tap: $0, enable: $1) },
        addGlobalMonitor: @escaping (@escaping (NSEvent) -> Void) -> Any? = {
            NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged, handler: $0)
        },
        addLocalMonitor: @escaping (@escaping (NSEvent) -> NSEvent?) -> Any? = {
            NSEvent.addLocalMonitorForEvents(matching: .flagsChanged, handler: $0)
        },
        removeMonitor: @escaping (Any) -> Void = { NSEvent.removeMonitor($0) }
    ) {
        self.store = store
        self.formatter = formatter
        self.modifierFlags = modifierFlags
        self.isTrusted = isTrusted
        self.createTap = createTap
        self.enableTap = enableTap
        self.addGlobalMonitor = addGlobalMonitor
        self.addLocalMonitor = addLocalMonitor
        self.removeMonitor = removeMonitor
    }

    /// Start monitoring for the global hotkey. Needs the Accessibility permission.
    func start() {
        guard eventTap == nil else { return }

        guard isTrusted() else {
            print("[HotkeyManager] Accessibility permission not granted")
            return
        }

        let eventMask: CGEventMask = (1 << CGEventType.keyDown.rawValue) |
                                      (1 << CGEventType.keyUp.rawValue) |
                                      (1 << CGEventType.flagsChanged.rawValue)

        // The HID level sees events before system shortcuts such as F5 dictation.
        guard let tap = createTap(.cghidEventTap, eventMask, hotkeyCallback, Unmanaged.passUnretained(self).toOpaque()) else {
            print("[HotkeyManager] Failed to create HID event tap, falling back to session tap")
            guard let sessionTap = createTap(.cgSessionEventTap, eventMask, hotkeyCallback, Unmanaged.passUnretained(self).toOpaque()) else {
                print("[HotkeyManager] Failed to create event tap")
                return
            }
            eventTap = sessionTap
            runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, sessionTap, 0)
            if let source = runLoopSource {
                CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
                enableTap(sessionTap, true)
                print("[HotkeyManager] Started monitoring with session event tap")
            }
            return
        }

        eventTap = tap
        runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)

        if let source = runLoopSource {
            CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
            enableTap(tap, true)
            print("[HotkeyManager] Started monitoring with HID event tap (can override system shortcuts)")
        }

        startFnKeyMonitor()
    }

    /// Watch flagsChanged events for the Globe/Fn key, both while another app is active and while this one is.
    private func startFnKeyMonitor() {
        guard shortcut.usesGlobeKey else { return }

        fnKeyMonitor = addGlobalMonitor { [weak self] event in
            self?.handleFnKeyFlags(event.modifierFlags)
        }

        let localMonitor = addLocalMonitor { [weak self] event in
            self?.handleFnKeyFlags(event.modifierFlags)
            return event
        }

        objc_setAssociatedObject(self, "localFnMonitor", localMonitor, .OBJC_ASSOCIATION_RETAIN)

        print("[HotkeyManager] Started NSEvent monitors for Globe/Fn key")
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

    /// Stop monitoring and forget a held hotkey without reporting it.
    func stop() {
        if let tap = eventTap {
            enableTap(tap, false)
        }

        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetCurrent(), source, .commonModes)
        }

        if let monitor = fnKeyMonitor {
            removeMonitor(monitor)
            fnKeyMonitor = nil
        }

        if let localMonitor = objc_getAssociatedObject(self, "localFnMonitor") {
            removeMonitor(localMonitor)
            objc_setAssociatedObject(self, "localFnMonitor", nil, .OBJC_ASSOCIATION_RETAIN)
        }

        eventTap = nil
        runLoopSource = nil
        matcher.stop()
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
        case .chordPressed:
            hotkeyLogger.info("Modifier-only hotkey DOWN detected!")
        case .chordReleased:
            hotkeyLogger.info("Modifier-only hotkey UP detected!")
        case .chordCancelledByKey:
            hotkeyLogger.info("Modifier-only hotkey CANCELLED by a key press")
        case .chordCancelledByModifier:
            hotkeyLogger.info("Modifier-only hotkey CANCELLED by an extra modifier")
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
    /// than two modifiers is rejected. A hotkey held at this moment stays held.
    func setHotkey(keyCode: UInt16?, modifiers: CGEventFlags) {
        let newShortcut = Shortcut(keyCode: keyCode, modifiers: modifiers)
        guard newShortcut.isValid else {
            hotkeyLogger.warning("Rejected a modifier-only hotkey with fewer than two modifiers")
            return
        }
        let wasGlobeKey = shortcut.usesGlobeKey

        matcher.rebind(to: newShortcut)
        store.save(newShortcut)

        if wasGlobeKey != newShortcut.usesGlobeKey {
            if let monitor = fnKeyMonitor {
                removeMonitor(monitor)
                fnKeyMonitor = nil
            }
            if let localMonitor = objc_getAssociatedObject(self, "localFnMonitor") {
                removeMonitor(localMonitor)
                objc_setAssociatedObject(self, "localFnMonitor", nil, .OBJC_ASSOCIATION_RETAIN)
            }

            if newShortcut.usesGlobeKey {
                startFnKeyMonitor()
            }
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

// MARK: - CGEvent Callback
private func hotkeyCallback(
    proxy: CGEventTapProxy,
    type: CGEventType,
    event: CGEvent,
    userInfo: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
        if let userInfo = userInfo {
            let manager = Unmanaged<HotkeyManager>.fromOpaque(userInfo).takeUnretainedValue()
            if let tap = manager.eventTap {
                manager.enableTap(tap, true)
            }
            manager.resetHeldState()
        }
        return Unmanaged.passUnretained(event)
    }
    
    guard let userInfo = userInfo else {
        return Unmanaged.passUnretained(event)
    }
    
    if event.getIntegerValueField(.eventSourceUserData) == TextInjectionService.syntheticEventTag {
        return Unmanaged.passUnretained(event)
    }
    
    let manager = Unmanaged<HotkeyManager>.fromOpaque(userInfo).takeUnretainedValue()
    
    if manager.handleEvent(event) {
        return nil
    }
    
    return Unmanaged.passUnretained(event)
}
