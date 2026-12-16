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
    /// Whether the callbacks of each step are checked; when not, only the end state and that no
    /// step is consumed are.
    let checksCallbacks: Bool

    init(_ name: String, _ shortcut: Shortcut, _ lines: [Line], recordings: (starts: Int, runningAtEnd: Bool)? = nil) {
        testDescription = name
        self.shortcut = shortcut
        self.lines = lines
        self.recordings = recordings
        checksCallbacks = true
    }

    /// A script whose steps must pass unconsumed, checked by its end state alone.
    init(_ name: String, _ shortcut: Shortcut, steps: [HotkeyStep], recordings: (starts: Int, runningAtEnd: Bool)) {
        testDescription = name
        self.shortcut = shortcut
        lines = steps.map { ($0, false, []) }
        self.recordings = recordings
        checksCallbacks = false
    }
}
