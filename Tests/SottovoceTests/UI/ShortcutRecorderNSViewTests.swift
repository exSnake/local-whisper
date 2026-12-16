import AppKit
import Carbon.HIToolbox
import Testing
@testable import Sottovoce

/// The recorder view's teardown paths, on a view that is never put in a window.
@MainActor
struct ShortcutRecorderNSViewTests {
    private let capture = CaptureControlSpy()
    private let monitor = FakeLocalMonitor()

    private func makeView(recorded: @escaping (UInt16?, CGEventFlags) -> Void = { _, _ in }, cancelled: @escaping () -> Void = {}) -> ShortcutRecorderNSView {
        let view = ShortcutRecorderNSView(session: ShortcutRecordingSession(
            capture: capture,
            addMonitor: monitor.add,
            removeMonitor: monitor.remove
        ))
        view.onShortcutRecorded = recorded
        view.onCancel = cancelled
        return view
    }

    private func commandK() throws -> NSEvent {
        try #require(NSEvent(cgEvent: KeyEvents.keyDown(kVK_ANSI_K, .maskCommand)))
    }

    @Test func acceptedShortcutIsReportedWithItsKeyAndModifiers() throws {
        var recorded: [Shortcut] = []
        let view = makeView(recorded: { recorded.append(Shortcut(keyCode: $0, modifiers: $1)) })
        view.startMonitoring()

        let handler = try #require(monitor.lastHandler)

        _ = handler(try commandK())

        #expect(recorded == [Shortcut(keyCode: UInt16(kVK_ANSI_K), modifiers: .maskCommand)])
        view.tearDown()
    }

    @Test func escapeCancels() throws {
        var cancels = 0
        let view = makeView(cancelled: { cancels += 1 })
        view.startMonitoring()

        let escape = try #require(NSEvent(cgEvent: KeyEvents.keyDown(kVK_Escape)))
        let handler = try #require(monitor.lastHandler)
        _ = handler(escape)

        #expect(cancels == 1)
        view.tearDown()
    }

    @Test func repeatedStartsAndStopsBeginAndEndTheCaptureOnce() {
        let view = makeView()

        view.startMonitoring()
        view.startMonitoring()
        view.stopMonitoring()
        view.stopMonitoring()

        #expect(capture.calls == [.begin, .end])
        #expect(monitor.live.isEmpty)
    }

    @Test func dismantlingEndsTheCaptureOnceAndSilencesTheMonitor() throws {
        var callbacks = 0
        let view = makeView(recorded: { _, _ in callbacks += 1 }, cancelled: { callbacks += 1 })
        view.startMonitoring()
        let handler = try #require(monitor.lastHandler)

        ShortcutRecorderField.dismantleNSView(view, coordinator: ())
        view.stopMonitoring()
        _ = handler(try commandK())

        #expect(capture.calls == [.begin, .end])
        #expect(monitor.live.isEmpty)
        #expect(callbacks == 0)
    }

    @Test func noRecordingStartsAfterDismantling() {
        let view = makeView()

        ShortcutRecorderField.dismantleNSView(view, coordinator: ())
        view.startMonitoring()

        #expect(capture.calls.isEmpty)
        #expect(monitor.handlers.isEmpty)
    }

    @Test func closingTheWindowEndsTheCaptureOnceAndCancels() throws {
        var recorded = 0
        var cancels = 0
        let view = makeView(recorded: { _, _ in recorded += 1 }, cancelled: { cancels += 1 })
        view.startMonitoring()
        let handler = try #require(monitor.lastHandler)

        view.windowWillClose(Notification(name: NSWindow.willCloseNotification))
        view.windowWillClose(Notification(name: NSWindow.willCloseNotification))
        _ = handler(try commandK())
        view.tearDown()

        #expect(capture.calls == [.begin, .end])
        #expect(cancels == 1)
        #expect(recorded == 0)
    }

    @Test func closingTheWindowWithoutARecordingDoesNotCancel() {
        var cancels = 0
        let view = makeView(cancelled: { cancels += 1 })

        view.windowWillClose(Notification(name: NSWindow.willCloseNotification))

        #expect(cancels == 0)
        #expect(capture.calls.isEmpty)
    }

    @Test func leavingTheWindowEndsTheCaptureOnceAndSilencesTheMonitor() throws {
        var callbacks = 0
        let view = makeView(recorded: { _, _ in callbacks += 1 }, cancelled: { callbacks += 1 })
        view.startMonitoring()
        let handler = try #require(monitor.lastHandler)

        view.viewWillMove(toWindow: nil)
        _ = handler(try commandK())
        view.tearDown()

        #expect(capture.calls == [.begin, .end])
        #expect(monitor.live.isEmpty)
        #expect(callbacks == 0)
    }
}
