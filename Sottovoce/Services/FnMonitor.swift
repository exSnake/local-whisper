import AppKit

/// Watches flagsChanged events with two monitors, a global one for while another app is active and
/// a local one for while this app is, and passes the modifiers of each event to a handler. Local
/// events continue to the app.
///
/// Main actor only, and AppKit runs the handlers on the main thread. `stop()` removes both monitors:
/// call it before releasing the monitor. Starting again without `stop()` leaves the earlier monitors
/// installed and forgets their tokens.
@MainActor
final class FnMonitor {
    /// Adds a global flagsChanged monitor and returns its token.
    typealias AddGlobal = (@escaping (NSEvent) -> Void) -> Any?
    /// Adds a local flagsChanged monitor and returns its token. The handler returns the event to deliver.
    typealias AddLocal = (@escaping (NSEvent) -> NSEvent?) -> Any?

    private let addGlobal: AddGlobal
    private let addLocal: AddLocal
    private let removeMonitor: (Any) -> Void

    private var globalToken: Any?
    private var localToken: Any?

    /// `addGlobal` and `addLocal` install the monitors and `removeMonitor` takes one away by its token.
    init(
        addGlobal: @escaping AddGlobal = { NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged, handler: $0) },
        addLocal: @escaping AddLocal = { NSEvent.addLocalMonitorForEvents(matching: .flagsChanged, handler: $0) },
        removeMonitor: @escaping (Any) -> Void = { NSEvent.removeMonitor($0) }
    ) {
        self.addGlobal = addGlobal
        self.addLocal = addLocal
        self.removeMonitor = removeMonitor
    }

    /// Installs both monitors. `onFlags` is kept until `stop()`.
    func start(onFlags: @escaping (NSEvent.ModifierFlags) -> Void) {
        globalToken = addGlobal { event in
            onFlags(event.modifierFlags)
        }
        localToken = addLocal { event in
            onFlags(event.modifierFlags)
            return event
        }
        print("[HotkeyManager] Started NSEvent monitors for Globe/Fn key")
    }

    /// Removes the monitors that are installed.
    func stop() {
        for token in [globalToken, localToken].compactMap({ $0 }) {
            removeMonitor(token)
        }
        globalToken = nil
        localToken = nil
    }
}
