import Testing
@testable import Sottovoce

/// A shortcut and a script of steps, each with whether the step is consumed and the callbacks it fires.
/// Steps other than tap events are never consumed.
struct HotkeyScenario: Sendable, CustomTestStringConvertible {
    typealias Line = (step: HotkeyStep, consumed: Bool, fires: [HotkeyCallbacks.Callback])

    let testDescription: String
    let shortcut: Shortcut
    let lines: [Line]
    /// How many recordings the replayed gesture starts, and whether one is running at the end.
    let recordings: (starts: Int, runningAtEnd: Bool)?

    init(_ name: String, _ shortcut: Shortcut, _ lines: [Line], recordings: (starts: Int, runningAtEnd: Bool)? = nil) {
        testDescription = name
        self.shortcut = shortcut
        self.lines = lines
        self.recordings = recordings
    }
}
