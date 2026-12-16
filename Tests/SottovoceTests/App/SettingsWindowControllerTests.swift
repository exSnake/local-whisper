import Testing
@testable import Sottovoce

@MainActor
final class SettingsWindowControllerTests {
    private let recorder = EventRecorder()
    private var windows: [FakeSettingsWindow] = []
    private lazy var controller = SettingsWindowController(
        makeWindow: { [unowned self] in
            let window = FakeSettingsWindow(number: windows.count + 1, recorder: recorder)
            recorder.record("make \(window.number)")
            windows.append(window)
            return window
        },
        activateApp: { [recorder] in recorder.record("activate") }
    )

    @Test func firstShowMakesAWindowBringsItToFrontThenActivates() {
        controller.show()
        #expect(recorder.events == ["make 1", "front 1", "activate"])
    }

    @Test func showingAgainWhileVisibleReusesTheWindow() {
        controller.show()
        controller.show()

        #expect(windows.count == 1)
        #expect(recorder.events == ["make 1", "front 1", "activate", "front 1", "activate"])
    }

    @Test func showingAfterTheWindowClosedMakesANewOne() {
        controller.show()
        windows[0].isVisible = false
        controller.show()

        #expect(windows.count == 2)
        #expect(recorder.events == ["make 1", "front 1", "activate", "make 2", "front 2", "activate"])
    }
}
