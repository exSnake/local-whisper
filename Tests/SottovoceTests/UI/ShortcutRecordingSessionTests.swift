import AppKit
import Carbon.HIToolbox
import Testing
@testable import Sottovoce

@MainActor
struct ShortcutRecordingSessionTests {
    private let capture = CaptureControlSpy()
    private let monitor = FakeLocalMonitor()

    private func makeSession() -> ShortcutRecordingSession {
        ShortcutRecordingSession(capture: capture, addMonitor: monitor.add, removeMonitor: monitor.remove)
    }

    @Test func startBeginsTheCaptureAndInstallsOneMonitorOnce() {
        let session = makeSession()

        session.start { _ in }
        session.start { _ in }

        #expect(session.isActive)
        #expect(capture.calls == [.begin])
        #expect(monitor.handlers.count == 1)
        session.stop()
    }

    @Test func stopRemovesTheMonitorAndEndsTheCaptureOnce() {
        let session = makeSession()
        session.start { _ in }

        session.stop()
        session.stop()

        #expect(!session.isActive)
        #expect(capture.calls == [.begin, .end])
        #expect(monitor.live.isEmpty)
    }

    @Test func stopWithoutARecordingDoesNothing() {
        makeSession().stop()

        #expect(capture.calls.isEmpty)
        #expect(monitor.removed.isEmpty)
    }

    @Test func eachRecordingBeginsAndEndsItsOwnCapture() {
        let session = makeSession()

        session.start { _ in }
        session.stop()
        session.start { _ in }
        session.stop()

        #expect(capture.calls == [.begin, .end, .begin, .end])
        #expect(monitor.removed == [1, 2])
    }

    @Test func keyEventsAreDecidedAndConsumedAndModifierEventsPass() throws {
        let session = makeSession()
        var decisions: [ShortcutCapture.Decision] = []
        session.start { decisions.append($0) }
        let handler = try #require(monitor.lastHandler)

        let modifiers = try #require(NSEvent(cgEvent: KeyEvents.flagsChanged(kVK_Command, .maskCommand)))
        let key = try #require(NSEvent(cgEvent: KeyEvents.keyDown(kVK_ANSI_K, [.maskCommand, .maskSecondaryFn])))
        let bare = try #require(NSEvent(cgEvent: KeyEvents.keyDown(kVK_ANSI_K)))
        let escape = try #require(NSEvent(cgEvent: KeyEvents.keyDown(kVK_Escape)))

        #expect(handler(modifiers) === modifiers)
        #expect(handler(key) == nil)
        #expect(handler(bare) == nil)
        #expect(handler(escape) == nil)
        #expect(decisions == [
            .pass,
            .accept(Shortcut(keyCode: UInt16(kVK_ANSI_K), modifiers: .maskCommand)),
            .beep,
            .cancel,
        ])
        session.stop()
    }

    @Test func aBareFunctionKeyIsRecordedAndShownAsItsKeycap() throws {
        let session = makeSession()
        var decisions: [ShortcutCapture.Decision] = []
        session.start { decisions.append($0) }
        let handler = try #require(monitor.lastHandler)

        let f5 = try #require(NSEvent(cgEvent: KeyEvents.keyDown(kVK_F5, [.maskSecondaryFn])))
        #expect(handler(f5) == nil)

        let recorded = Shortcut(keyCode: UInt16(kVK_F5), modifiers: [])
        #expect(decisions == [.accept(recorded)])
        let keycaps = ShortcutFormatter(keyName: { _ in nil }).keycaps(of: recorded)
        #expect(DictationPaneState(shortcut: recorded, keycaps: keycaps, isCapturing: false).keycaps == [.label("F5")])
        session.stop()
    }

    @Test func aNewRecordingForgetsTheChordOfTheLastOne() throws {
        let session = makeSession()
        session.start { _ in }
        let first = try #require(monitor.lastHandler)
        let held = try #require(NSEvent(cgEvent: KeyEvents.flagsChanged(kVK_Shift, [.maskControl, .maskShift])))
        _ = first(held)
        session.stop()

        var decisions: [ShortcutCapture.Decision] = []
        session.start { decisions.append($0) }
        let second = try #require(monitor.lastHandler)
        let released = try #require(NSEvent(cgEvent: KeyEvents.flagsChanged(kVK_Shift, [])))
        _ = second(released)

        #expect(decisions == [.pass])
        session.stop()
    }

    @Test func noDecisionIsReportedAfterStop() throws {
        let session = makeSession()
        var decisions: [ShortcutCapture.Decision] = []
        session.start { decisions.append($0) }
        let handler = try #require(monitor.lastHandler)

        session.stop()
        let key = try #require(NSEvent(cgEvent: KeyEvents.keyDown(kVK_ANSI_K, .maskCommand)))

        #expect(handler(key) === key)
        #expect(decisions.isEmpty)
    }
}
