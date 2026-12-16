import AppKit
import CoreGraphics
@testable import Sottovoce

/// Stands in for Accessibility trust, event tap creation and the flagsChanged event monitors.
/// Taps are plain Mach ports that never receive events; monitors are numbered tokens.
@MainActor
final class FakeInputSystem {
    var trusted = true
    /// Locations where creating a tap fails.
    var failingLocations: [CGEventTapLocation] = []

    private(set) var requestedLocations: [CGEventTapLocation] = []
    private(set) var requestedMask: CGEventMask?
    private(set) var ports: [CFMachPort] = []
    private(set) var enables: [Bool] = []
    private(set) var globalMonitors: [Int: (NSEvent) -> Void] = [:]
    private(set) var localMonitors: [Int: (NSEvent) -> NSEvent?] = [:]
    private(set) var removedMonitors: [Int] = []

    private var callback: CGEventTapCallBack?
    private var userInfo: UnsafeMutableRawPointer?
    private var nextToken = 0

    isolated deinit {
        ports.forEach(CFMachPortInvalidate)
    }

    /// A manager whose system calls all land in this fake.
    func manager(store: ShortcutStore) -> HotkeyManager {
        HotkeyManager(
            store: store,
            eventTap: EventTap(
                isTrusted: { self.trusted },
                createTap: { self.createTap(at: $0, mask: $1, callback: $2, userInfo: $3) },
                enableTap: { _, enable in self.enables.append(enable) }
            ),
            fnMonitor: fnMonitor()
        )
    }

    /// A Fn monitor whose monitors are installed in and removed from this fake.
    func fnMonitor() -> FnMonitor {
        FnMonitor(
            addGlobal: { handler in self.addMonitor { self.globalMonitors[$0] = handler } },
            addLocal: { handler in self.addMonitor { self.localMonitors[$0] = handler } },
            removeMonitor: { self.removeMonitor($0) }
        )
    }

    /// Runs the callback of the last tap created, as the system would, and returns the event it lets through.
    func deliver(_ type: CGEventType, _ event: CGEvent) -> CGEvent? {
        callback?(OpaquePointer(bitPattern: 1)!, type, event, userInfo)?.takeUnretainedValue()
    }

    /// Whether the run loop source of the last tap created is on the main run loop.
    var tapIsOnMainRunLoop: Bool {
        guard let port = ports.last, let source = CFMachPortCreateRunLoopSource(nil, port, 0) else { return false }
        return CFRunLoopContainsSource(CFRunLoopGetMain(), source, .commonModes)
    }

    var liveMonitors: Set<Int> {
        Set(globalMonitors.keys).union(localMonitors.keys).subtracting(removedMonitors)
    }

    private func createTap(
        at location: CGEventTapLocation,
        mask: CGEventMask,
        callback: CGEventTapCallBack,
        userInfo: UnsafeMutableRawPointer?
    ) -> CFMachPort? {
        requestedLocations.append(location)
        guard !failingLocations.contains(location) else { return nil }
        var context = CFMachPortContext(version: 0, info: nil, retain: nil, release: nil, copyDescription: nil)
        guard let port = CFMachPortCreate(nil, { _, _, _, _ in }, &context, nil) else { return nil }
        requestedMask = mask
        self.callback = callback
        self.userInfo = userInfo
        ports.append(port)
        return port
    }

    private func addMonitor(_ store: (Int) -> Void) -> Any? {
        nextToken += 1
        store(nextToken)
        return nextToken
    }

    private func removeMonitor(_ token: Any) {
        removedMonitors.append(token as! Int)
    }
}
