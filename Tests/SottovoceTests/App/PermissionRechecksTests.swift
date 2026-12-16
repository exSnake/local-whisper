import AppKit
import Testing
@testable import Sottovoce

@MainActor
struct PermissionRechecksTests {
    private let center = NotificationCenter()
    private let recorder = EventRecorder()

    private func makeRechecks() -> PermissionRechecks {
        PermissionRechecks(center: center) { [recorder] in recorder.record("recheck") }
    }

    @Test func theAppBecomingActiveChecksAgain() {
        let rechecks = makeRechecks()

        center.post(name: NSApplication.didBecomeActiveNotification, object: nil)

        #expect(recorder.events == ["recheck"])
        withExtendedLifetime(rechecks) {}
    }

    @Test func aWindowBecomingKeyChecksAgain() {
        let rechecks = makeRechecks()

        center.post(name: NSWindow.didBecomeKeyNotification, object: nil)

        #expect(recorder.events == ["recheck"])
        withExtendedLifetime(rechecks) {}
    }

    @Test func otherNotificationsCheckNothing() {
        let rechecks = makeRechecks()

        center.post(name: NSApplication.didResignActiveNotification, object: nil)
        center.post(name: NSWindow.didResignKeyNotification, object: nil)

        #expect(recorder.events.isEmpty)
        withExtendedLifetime(rechecks) {}
    }
}
