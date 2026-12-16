@testable import Sottovoce

/// A Settings window that only records being brought to the front.
@MainActor
final class FakeSettingsWindow: SettingsWindow {
    let number: Int
    var isVisible = false
    private let recorder: EventRecorder

    init(number: Int, recorder: EventRecorder) {
        self.number = number
        self.recorder = recorder
    }

    func bringToFront() {
        isVisible = true
        recorder.record("front \(number)")
    }
}
