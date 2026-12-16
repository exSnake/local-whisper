import ApplicationServices
import CoreGraphics

/// A keyboard event tap for keyDown, keyUp and flagsChanged events. It is created at the HID level,
/// which sees events before system shortcuts, or at the session level when that fails.
///
/// Each event reaches the handler synchronously inside the tap callback, and the handler's answer
/// decides whether the event is consumed. Events tagged with `KeyEventPoster.syntheticEventTag`
/// pass without reaching it. When the system disables the tap, the tap is enabled again and
/// `onReset` runs, since events may have been missed.
///
/// Main actor only: `install` adds the tap to the main run loop, so the callback runs on the main
/// thread, and `remove` takes it off. The callback holds an unretained pointer to this object:
/// call `remove` before releasing it.
@MainActor
final class EventTap {
    /// Answers whether an event is consumed. Runs synchronously on the tap's run loop.
    typealias Handler = (CGEvent) -> Bool
    /// Creates a tap at a location for an event mask, with the callback and the userInfo it receives.
    /// Returns `nil` when the system refuses.
    typealias Factory = (CGEventTapLocation, CGEventMask, CGEventTapCallBack, UnsafeMutableRawPointer?) -> CFMachPort?

    private static let keyboardEvents: CGEventMask = (1 << CGEventType.keyDown.rawValue) |
                                                     (1 << CGEventType.keyUp.rawValue) |
                                                     (1 << CGEventType.flagsChanged.rawValue)

    private let isTrusted: () -> Bool
    private let createTap: Factory
    private let enableTap: (CFMachPort, Bool) -> Void

    private var port: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var handler: Handler?
    private var onReset: (() -> Void)?

    /// `isTrusted` reports the Accessibility permission, `createTap` makes the tap and `enableTap`
    /// turns it on or off.
    init(
        isTrusted: @escaping () -> Bool = { AXIsProcessTrusted() },
        createTap: @escaping Factory = EventTap.systemTap,
        enableTap: @escaping (CFMachPort, Bool) -> Void = { CGEvent.tapEnable(tap: $0, enable: $1) }
    ) {
        self.isTrusted = isTrusted
        self.createTap = createTap
        self.enableTap = enableTap
    }

    /// Whether a tap is installed.
    var isInstalled: Bool { port != nil }

    /// Creates the tap, adds it to the current run loop and enables it. Returns the location of the
    /// tap, or `nil` when one is already installed, the Accessibility permission is missing or both
    /// locations fail. `handler` and `onReset` are kept until `remove()`.
    func install(handler: @escaping Handler, onReset: @escaping () -> Void) -> CGEventTapLocation? {
        guard port == nil else { return nil }

        guard isTrusted() else {
            print("[HotkeyManager] Accessibility permission not granted")
            return nil
        }

        self.handler = handler
        self.onReset = onReset
        let userInfo = Unmanaged.passUnretained(self).toOpaque()

        let location: CGEventTapLocation
        if let tap = createTap(.cghidEventTap, Self.keyboardEvents, eventTapCallback, userInfo) {
            port = tap
            location = .cghidEventTap
        } else {
            print("[HotkeyManager] Failed to create HID event tap, falling back to session tap")
            guard let tap = createTap(.cgSessionEventTap, Self.keyboardEvents, eventTapCallback, userInfo) else {
                print("[HotkeyManager] Failed to create event tap")
                return nil
            }
            port = tap
            location = .cgSessionEventTap
        }

        runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0)
        if let port, let runLoopSource {
            CFRunLoopAddSource(CFRunLoopGetCurrent(), runLoopSource, .commonModes)
            enableTap(port, true)
            if location == .cghidEventTap {
                print("[HotkeyManager] Started monitoring with HID event tap (can override system shortcuts)")
            } else {
                print("[HotkeyManager] Started monitoring with session event tap")
            }
        }
        return location
    }

    /// Disables the tap, takes it off the current run loop and drops the handlers. Safe to call
    /// when nothing is installed.
    func remove() {
        if let port {
            enableTap(port, false)
        }
        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetCurrent(), runLoopSource, .commonModes)
        }
        port = nil
        runLoopSource = nil
        handler = nil
        onReset = nil
    }

    /// Whether the callback swallows `event`, after recovering the tap when `type` says it was disabled.
    fileprivate func consumes(_ event: CGEvent, ofType type: CGEventType) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let port {
                enableTap(port, true)
            }
            onReset?()
            return false
        }
        if event.getIntegerValueField(.eventSourceUserData) == KeyEventPoster.syntheticEventTag {
            return false
        }
        return handler?(event) ?? false
    }

    /// The system tap at `location`, inserted ahead of other taps and able to consume events.
    nonisolated static func systemTap(
        at location: CGEventTapLocation,
        mask: CGEventMask,
        callback: CGEventTapCallBack,
        userInfo: UnsafeMutableRawPointer?
    ) -> CFMachPort? {
        CGEvent.tapCreate(
            tap: location,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: callback,
            userInfo: userInfo
        )
    }
}

private func eventTapCallback(
    proxy: CGEventTapProxy,
    type: CGEventType,
    event: CGEvent,
    userInfo: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    guard let userInfo else { return Unmanaged.passUnretained(event) }
    let tap = Unmanaged<EventTap>.fromOpaque(userInfo).takeUnretainedValue()
    // `install` puts the tap on the main run loop, so the event never leaves the main thread.
    nonisolated(unsafe) let event = event
    let consumed = MainActor.assumeIsolated { tap.consumes(event, ofType: type) }
    return consumed ? nil : Unmanaged.passUnretained(event)
}
