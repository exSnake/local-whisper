import Carbon.HIToolbox
import CoreGraphics
@testable import Sottovoce

/// Scripts for `HotkeyManagerEventTests`, grouped by the kind of shortcut they exercise.
enum HotkeyScenarios {
    private static let cs: CGEventFlags = [.maskControl, .maskShift]
    private static let fn: CGEventFlags = .maskSecondaryFn
    private static let shiftFn: CGEventFlags = [.maskShift, .maskSecondaryFn]

    private static let controlShiftSpace = Shortcut(keyCode: UInt16(kVK_Space), modifiers: [.maskControl, .maskShift])
    private static let bareF5 = Shortcut(keyCode: UInt16(kVK_F5), modifiers: [])
    private static let fnF5 = Shortcut(keyCode: UInt16(kVK_F5), modifiers: .maskSecondaryFn)
    private static let chord = Shortcut(keyCode: nil, modifiers: [.maskControl, .maskShift])
    private static let globe = Shortcut(keyCode: UInt16(kVK_Function), modifiers: [])
    private static let controlGlobe = Shortcut(keyCode: UInt16(kVK_Function), modifiers: .maskControl)
    private static let co: CGEventFlags = [.maskCommand, .maskAlternate]
    private static let commandOptionChord = Shortcut.default

    /// Command and Option pressed in that order, then `key` with `flags`, pressed and released while both
    /// are held, before the chord's hold threshold. The key always reaches the app and nothing records.
    private static func commandOptionShortcut(_ key: Int, _ flags: CGEventFlags) -> [HotkeyScenario.Line] {
        [
            (.flagsChanged(kVK_Command, .maskCommand), false, []),
            (.flagsChanged(kVK_Option, co), false, [.down]),
            (.keyDown(key, flags), false, [.cancel]),
            (.keyUp(key, flags), false, []),
            (.flagsChanged(kVK_Option, .maskCommand), false, []),
            (.flagsChanged(kVK_Command, []), false, []),
        ]
    }

    /// A state of the Command+Option gesture: the steps that reach it, the modifiers they leave held,
    /// and how many recordings it has started.
    private struct ChordState {
        let name: String
        let steps: [HotkeyStep]
        let held: CGEventFlags
        let starts: Int
    }

    private static let chordStates: [ChordState] = [
        ChordState(name: "held short of the threshold", steps: [
            .flagsChanged(kVK_Command, .maskCommand), .flagsChanged(kVK_Option, co),
        ], held: co, starts: 0),
        ChordState(name: "tapped", steps: [
            .flagsChanged(kVK_Command, .maskCommand), .flagsChanged(kVK_Option, co),
            .flagsChanged(kVK_Option, .maskCommand), .flagsChanged(kVK_Command, []),
        ], held: [], starts: 0),
        ChordState(name: "tapped with Command still held", steps: [
            .flagsChanged(kVK_Command, .maskCommand), .flagsChanged(kVK_Option, co),
            .flagsChanged(kVK_Option, .maskCommand),
        ], held: .maskCommand, starts: 0),
        ChordState(name: "pressed a second time", steps: [
            .flagsChanged(kVK_Command, .maskCommand), .flagsChanged(kVK_Option, co),
            .flagsChanged(kVK_Option, .maskCommand), .flagsChanged(kVK_Option, co),
        ], held: co, starts: 0),
        ChordState(name: "held and recording", steps: [
            .flagsChanged(kVK_Command, .maskCommand), .flagsChanged(kVK_Option, co), .hold,
        ], held: co, starts: 1),
        ChordState(name: "pressed to stop a latched recording", steps: [
            .flagsChanged(kVK_Command, .maskCommand), .flagsChanged(kVK_Option, co),
            .flagsChanged(kVK_Option, .maskCommand), .flagsChanged(kVK_Option, co),
            .flagsChanged(kVK_Option, .maskCommand), .hold, .flagsChanged(kVK_Option, co),
        ], held: co, starts: 1),
    ]

    /// Every input the matcher can receive other than the chord's own modifiers, with `held` modifiers down.
    private static func foreignInputs(held h: CGEventFlags) -> [(name: String, steps: [HotkeyStep])] {
        [
            ("a key", [.keyDown(kVK_ANSI_A, h), .keyUp(kVK_ANSI_A, h)]),
            ("a key repeat", [.keyDown(kVK_ANSI_A, h, autorepeat: true)]),
            ("a key release alone", [.keyUp(kVK_ANSI_A, h)]),
            ("an arrow with the Fn flag", [.keyDown(kVK_LeftArrow, h.union(fn)), .keyUp(kVK_LeftArrow, h.union(fn))]),
            ("Globe", [.flagsChanged(kVK_Function, h.union(fn)), .flagsChanged(kVK_Function, h)]),
            ("the Globe key of newer keyboards", [.flagsChanged(179, h.union(fn)), .flagsChanged(179, h)]),
            ("Caps Lock", [.flagsChanged(kVK_CapsLock, h.union(.maskAlphaShift)), .flagsChanged(kVK_CapsLock, h)]),
            ("Shift", [.flagsChanged(kVK_Shift, h.union(.maskShift)), .flagsChanged(kVK_Shift, h)]),
            ("Control", [.flagsChanged(kVK_Control, h.union(.maskControl)), .flagsChanged(kVK_Control, h)]),
            ("the Fn monitor", [.fnMonitor(.function), .fnMonitor([])]),
            ("a tap disabled", [.tapReset]),
            ("monitoring stopping", [.stopMonitoring]),
            ("a new shortcut", [.setHotkey(keyCode: kVK_F5, [])]),
            ("a shortcut capture", [.beginCapture, .endCapture(held: h)]),
        ]
    }

    /// Steps that release `held`, Option first.
    private static func release(_ held: CGEventFlags) -> [HotkeyStep] {
        var steps: [HotkeyStep] = []
        if held.contains(.maskAlternate) {
            steps.append(.flagsChanged(kVK_Option, held.subtracting(.maskAlternate)))
        }
        if held.contains(.maskCommand) {
            steps.append(.flagsChanged(kVK_Command, []))
        }
        return steps
    }

    /// Every chord state against every foreign input, then the modifiers released, a fresh chord tap
    /// and time passing: nothing records beyond what the state started, nothing is left recording,
    /// no timer is pending, no event is consumed and no released modifier stays shown downstream.
    static let commandOptionMatrix: [HotkeyScenario] = chordStates.flatMap { state in
        foreignInputs(held: state.held).map { input in
            let tap: [HotkeyStep] = [
                .flagsChanged(kVK_Command, .maskCommand), .flagsChanged(kVK_Option, co),
                .flagsChanged(kVK_Option, .maskCommand), .flagsChanged(kVK_Command, []),
            ]
            return HotkeyScenario(
                "\(input.name) while \(state.name)",
                commandOptionChord,
                steps: state.steps + input.steps + release(state.held) + tap + [.hold],
                recordings: (state.starts, false)
            )
        }
    }

    static let commandOption: [HotkeyScenario] = [
        HotkeyScenario("Command then Option held records until Option is released", commandOptionChord, [
            (.flagsChanged(kVK_Command, .maskCommand), false, []),
            (.flagsChanged(kVK_Option, co), false, [.down]),
            (.hold, false, []),
            (.flagsChanged(kVK_Option, .maskCommand), false, [.up]),
            (.flagsChanged(kVK_Command, []), false, []),
        ], recordings: (1, false)),
        HotkeyScenario("Option then Command held records until Command is released", commandOptionChord, [
            (.flagsChanged(kVK_Option, .maskAlternate), false, []),
            (.flagsChanged(kVK_Command, co), false, [.down]),
            (.hold, false, []),
            (.flagsChanged(kVK_Command, .maskAlternate), false, [.up]),
            (.flagsChanged(kVK_Option, []), false, []),
        ], recordings: (1, false)),
        HotkeyScenario("a double tap latches the recording", commandOptionChord, [
            (.flagsChanged(kVK_Command, .maskCommand), false, []),
            (.flagsChanged(kVK_Option, co), false, [.down]),
            (.flagsChanged(kVK_Option, .maskCommand), false, [.up]),
            (.flagsChanged(kVK_Option, co), false, [.down]),
            (.flagsChanged(kVK_Option, .maskCommand), false, [.up]),
            (.flagsChanged(kVK_Command, []), false, []),
            (.hold, false, []),
        ], recordings: (1, true)),
        HotkeyScenario("the chord pressed again stops a latched recording on its release", commandOptionChord, [
            (.flagsChanged(kVK_Command, .maskCommand), false, []),
            (.flagsChanged(kVK_Option, co), false, [.down]),
            (.flagsChanged(kVK_Option, .maskCommand), false, [.up]),
            (.flagsChanged(kVK_Option, co), false, [.down]),
            (.flagsChanged(kVK_Option, .maskCommand), false, [.up]),
            (.hold, false, []),
            (.flagsChanged(kVK_Option, co), false, [.down]),
            (.flagsChanged(kVK_Option, .maskCommand), false, [.up]),
            (.flagsChanged(kVK_Command, []), false, []),
        ], recordings: (1, false)),
        HotkeyScenario("a second Option press is provisional and D joining it records nothing", commandOptionChord, [
            (.flagsChanged(kVK_Command, .maskCommand), false, []),
            (.flagsChanged(kVK_Option, co), false, [.down]),
            (.flagsChanged(kVK_Option, .maskCommand), false, [.up]),
            (.flagsChanged(kVK_Option, co), false, [.down]),
            (.keyDown(kVK_ANSI_D, co), false, [.cancel]),
            (.keyUp(kVK_ANSI_D, co), false, []),
            (.flagsChanged(kVK_Option, .maskCommand), false, []),
            (.flagsChanged(kVK_Command, []), false, []),
            (.hold, false, []),
        ], recordings: (0, false)),
        HotkeyScenario("a second chord press held past the threshold starts and latches", commandOptionChord, [
            (.flagsChanged(kVK_Command, .maskCommand), false, []),
            (.flagsChanged(kVK_Option, co), false, [.down]),
            (.flagsChanged(kVK_Option, .maskCommand), false, [.up]),
            (.flagsChanged(kVK_Option, co), false, [.down]),
            (.hold, false, []),
            (.flagsChanged(kVK_Option, .maskCommand), false, [.up]),
            (.flagsChanged(kVK_Command, []), false, []),
            (.hold, false, []),
        ], recordings: (1, true)),
        HotkeyScenario("a key typed between two chord taps forgets the first tap", commandOptionChord, [
            (.flagsChanged(kVK_Command, .maskCommand), false, []),
            (.flagsChanged(kVK_Option, co), false, [.down]),
            (.flagsChanged(kVK_Option, .maskCommand), false, [.up]),
            (.flagsChanged(kVK_Command, []), false, []),
            (.keyDown(kVK_ANSI_A), false, [.cancel]),
            (.keyUp(kVK_ANSI_A), false, []),
            (.keyDown(kVK_ANSI_B), false, []),
            (.keyUp(kVK_ANSI_B), false, []),
            (.flagsChanged(kVK_Command, .maskCommand), false, []),
            (.flagsChanged(kVK_Option, co), false, [.down]),
            (.flagsChanged(kVK_Option, .maskCommand), false, [.up]),
            (.flagsChanged(kVK_Command, []), false, []),
            (.hold, false, []),
        ], recordings: (0, false)),
        HotkeyScenario("a key typed under Command between two chord taps forgets the first tap", commandOptionChord, [
            (.flagsChanged(kVK_Command, .maskCommand), false, []),
            (.flagsChanged(kVK_Option, co), false, [.down]),
            (.flagsChanged(kVK_Option, .maskCommand), false, [.up]),
            (.keyDown(kVK_ANSI_A, .maskCommand), false, [.cancel]),
            (.keyUp(kVK_ANSI_A, .maskCommand), false, []),
            (.flagsChanged(kVK_Option, co), false, []),
            (.flagsChanged(kVK_Option, .maskCommand), false, []),
            (.flagsChanged(kVK_Command, []), false, []),
            (.hold, false, []),
        ], recordings: (0, false)),
        HotkeyScenario("stopping while the chord is held short of its threshold records nothing", commandOptionChord, [
            (.flagsChanged(kVK_Command, .maskCommand), false, []),
            (.flagsChanged(kVK_Option, co), false, [.down]),
            (.stopMonitoring, false, [.cancel]),
            (.hold, false, []),
        ], recordings: (0, false)),
        HotkeyScenario("stopping after a chord tap forgets the tap", commandOptionChord, [
            (.flagsChanged(kVK_Command, .maskCommand), false, []),
            (.flagsChanged(kVK_Option, co), false, [.down]),
            (.flagsChanged(kVK_Option, .maskCommand), false, [.up]),
            (.flagsChanged(kVK_Command, []), false, []),
            (.stopMonitoring, false, [.cancel]),
            (.hold, false, []),
        ], recordings: (0, false)),
        HotkeyScenario("stopping with nothing pending reports nothing", commandOptionChord, [
            (.flagsChanged(kVK_Command, .maskCommand), false, []),
            (.flagsChanged(kVK_Command, []), false, []),
            (.stopMonitoring, false, []),
        ], recordings: (0, false)),
        HotkeyScenario("a new shortcut while the chord is held short of its threshold records nothing", commandOptionChord, [
            (.flagsChanged(kVK_Command, .maskCommand), false, []),
            (.flagsChanged(kVK_Option, co), false, [.down]),
            (.setHotkey(keyCode: kVK_F5, []), false, [.cancel]),
            (.flagsChanged(kVK_Option, .maskCommand), false, []),
            (.flagsChanged(kVK_Command, []), false, []),
            (.hold, false, []),
        ], recordings: (0, false)),
        HotkeyScenario("a new shortcut after a chord tap forgets the tap", commandOptionChord, [
            (.flagsChanged(kVK_Command, .maskCommand), false, []),
            (.flagsChanged(kVK_Option, co), false, [.down]),
            (.flagsChanged(kVK_Option, .maskCommand), false, [.up]),
            (.flagsChanged(kVK_Command, []), false, []),
            (.setHotkey(keyCode: kVK_F5, []), false, [.cancel]),
            (.hold, false, []),
        ], recordings: (0, false)),
        HotkeyScenario("a tap disabled during the second press cancels it", commandOptionChord, [
            (.flagsChanged(kVK_Command, .maskCommand), false, []),
            (.flagsChanged(kVK_Option, co), false, [.down]),
            (.flagsChanged(kVK_Option, .maskCommand), false, [.up]),
            (.flagsChanged(kVK_Option, co), false, [.down]),
            (.tapReset, false, [.cancel]),
            (.keyDown(kVK_ANSI_D, co), false, []),
            (.keyUp(kVK_ANSI_D, co), false, []),
            (.flagsChanged(kVK_Option, .maskCommand), false, []),
            (.flagsChanged(kVK_Command, []), false, []),
            (.hold, false, []),
        ], recordings: (0, false)),
        HotkeyScenario("a tap disabled during the first press leaves no tap for a later one", commandOptionChord, [
            (.flagsChanged(kVK_Command, .maskCommand), false, []),
            (.flagsChanged(kVK_Option, co), false, [.down]),
            (.tapReset, false, [.cancel]),
            (.flagsChanged(kVK_Option, .maskCommand), false, []),
            (.flagsChanged(kVK_Command, []), false, []),
            (.keyDown(kVK_ANSI_A), false, []),
            (.keyUp(kVK_ANSI_A), false, []),
            (.flagsChanged(kVK_Command, .maskCommand), false, []),
            (.flagsChanged(kVK_Option, co), false, [.down]),
            (.flagsChanged(kVK_Option, .maskCommand), false, [.up]),
            (.flagsChanged(kVK_Command, []), false, []),
            (.stopMonitoring, false, [.cancel]),
            (.hold, false, []),
        ], recordings: (0, false)),
        HotkeyScenario("Globe between two chord taps forgets the first tap", commandOptionChord, [
            (.flagsChanged(kVK_Command, .maskCommand), false, []),
            (.flagsChanged(kVK_Option, co), false, [.down]),
            (.flagsChanged(kVK_Option, .maskCommand), false, [.up]),
            (.flagsChanged(kVK_Command, []), false, []),
            (.flagsChanged(kVK_Function, fn), false, [.cancel]),
            (.flagsChanged(kVK_Function, []), false, []),
            (.flagsChanged(kVK_Command, .maskCommand), false, []),
            (.flagsChanged(kVK_Option, co), false, [.down]),
            (.flagsChanged(kVK_Option, .maskCommand), false, [.up]),
            (.flagsChanged(kVK_Command, []), false, []),
            (.hold, false, []),
        ], recordings: (0, false)),
        HotkeyScenario("the Globe key of newer keyboards between two chord taps forgets the first tap", commandOptionChord, [
            (.flagsChanged(kVK_Command, .maskCommand), false, []),
            (.flagsChanged(kVK_Option, co), false, [.down]),
            (.flagsChanged(kVK_Option, .maskCommand), false, [.up]),
            (.flagsChanged(kVK_Command, []), false, []),
            (.flagsChanged(179, fn), false, [.cancel]),
            (.flagsChanged(179, []), false, []),
            (.flagsChanged(kVK_Command, .maskCommand), false, []),
            (.flagsChanged(kVK_Option, co), false, [.down]),
            (.flagsChanged(kVK_Option, .maskCommand), false, [.up]),
            (.flagsChanged(kVK_Command, []), false, []),
            (.hold, false, []),
        ], recordings: (0, false)),
        HotkeyScenario("a stray Fn flag on the chord's own keys keeps a double tap", commandOptionChord, [
            (.flagsChanged(kVK_Command, .maskCommand), false, []),
            (.flagsChanged(kVK_Option, co), false, [.down]),
            (.flagsChanged(kVK_Option, [.maskCommand, .maskSecondaryFn]), false, [.up]),
            (.flagsChanged(kVK_Option, [.maskCommand, .maskAlternate, .maskSecondaryFn]), false, [.down]),
            (.flagsChanged(kVK_Option, .maskCommand), false, [.up]),
            (.flagsChanged(kVK_Command, []), false, []),
            (.hold, false, []),
        ], recordings: (1, true)),
        HotkeyScenario("Command Option Esc reaches the system", commandOptionChord,
                       commandOptionShortcut(kVK_Escape, co), recordings: (0, false)),
        HotkeyScenario("Command Option D reaches the app", commandOptionChord,
                       commandOptionShortcut(kVK_ANSI_D, co), recordings: (0, false)),
        HotkeyScenario("Command Option V reaches the app", commandOptionChord,
                       commandOptionShortcut(kVK_ANSI_V, co), recordings: (0, false)),
        HotkeyScenario("Command Option arrow reaches the app", commandOptionChord,
                       commandOptionShortcut(kVK_LeftArrow, [.maskCommand, .maskAlternate, .maskSecondaryFn]), recordings: (0, false)),
        HotkeyScenario("Shift joining the chord cancels it and the shortcut reaches the app", commandOptionChord, [
            (.flagsChanged(kVK_Command, .maskCommand), false, []),
            (.flagsChanged(kVK_Option, co), false, [.down]),
            (.flagsChanged(kVK_Shift, [.maskCommand, .maskAlternate, .maskShift]), false, [.cancel]),
            (.keyDown(kVK_ANSI_K, [.maskCommand, .maskAlternate, .maskShift]), false, []),
            (.keyUp(kVK_ANSI_K, [.maskCommand, .maskAlternate, .maskShift]), false, []),
            (.flagsChanged(kVK_Shift, co), false, []),
            (.flagsChanged(kVK_Option, .maskCommand), false, []),
            (.flagsChanged(kVK_Command, []), false, []),
        ], recordings: (0, false)),
        HotkeyScenario("Command Shift Option pressed before the key never presses the chord", commandOptionChord, [
            (.flagsChanged(kVK_Command, .maskCommand), false, []),
            (.flagsChanged(kVK_Shift, [.maskCommand, .maskShift]), false, []),
            (.flagsChanged(kVK_Option, [.maskCommand, .maskAlternate, .maskShift]), false, []),
            (.keyDown(kVK_ANSI_K, [.maskCommand, .maskAlternate, .maskShift]), false, []),
            (.keyUp(kVK_ANSI_K, [.maskCommand, .maskAlternate, .maskShift]), false, []),
            (.flagsChanged(kVK_Shift, co), false, []),
            (.flagsChanged(kVK_Option, .maskCommand), false, []),
            (.flagsChanged(kVK_Command, []), false, []),
        ], recordings: (0, false)),
        HotkeyScenario("a key joining a running recording cancels it and reaches the app", commandOptionChord, [
            (.flagsChanged(kVK_Command, .maskCommand), false, []),
            (.flagsChanged(kVK_Option, co), false, [.down]),
            (.hold, false, []),
            (.keyDown(kVK_ANSI_D, co), false, [.cancel]),
            (.keyUp(kVK_ANSI_D, co), false, []),
            (.flagsChanged(kVK_Option, .maskCommand), false, []),
            (.flagsChanged(kVK_Command, []), false, []),
        ], recordings: (1, false)),
        HotkeyScenario("Command Tab, Command C and Option A never trigger it", commandOptionChord, [
            (.flagsChanged(kVK_Command, .maskCommand), false, []),
            (.keyDown(kVK_Tab, .maskCommand), false, []),
            (.keyUp(kVK_Tab, .maskCommand), false, []),
            (.keyDown(kVK_ANSI_C, .maskCommand), false, []),
            (.keyUp(kVK_ANSI_C, .maskCommand), false, []),
            (.flagsChanged(kVK_Command, []), false, []),
            (.flagsChanged(kVK_Option, .maskAlternate), false, []),
            (.keyDown(kVK_ANSI_A, .maskAlternate), false, []),
            (.keyUp(kVK_ANSI_A, .maskAlternate), false, []),
            (.flagsChanged(kVK_Option, []), false, []),
        ], recordings: (0, false)),
        HotkeyScenario("Option joining Command after Command Tab stays blocked until Command lifts", commandOptionChord, [
            (.flagsChanged(kVK_Command, .maskCommand), false, []),
            (.keyDown(kVK_Tab, .maskCommand), false, []),
            (.keyUp(kVK_Tab, .maskCommand), false, []),
            (.flagsChanged(kVK_Option, co), false, []),
            (.flagsChanged(kVK_Option, .maskCommand), false, []),
            (.flagsChanged(kVK_Command, []), false, []),
        ], recordings: (0, false)),
    ]

    static let keyShortcut: [HotkeyScenario] = [
        HotkeyScenario("stopping while held reports nothing", controlShiftSpace, [
            (.keyDown(kVK_Space, cs), true, [.down]),
            (.stopMonitoring, false, []),
        ]),
        HotkeyScenario("a key typed after a release reports nothing", controlShiftSpace, [
            (.keyDown(kVK_Space, cs), true, [.down]),
            (.keyUp(kVK_Space, cs), true, [.up]),
            (.flagsChanged(kVK_Shift, .maskControl), false, []),
            (.flagsChanged(kVK_Control, []), false, []),
            (.keyDown(kVK_ANSI_A), false, []),
            (.keyUp(kVK_ANSI_A), false, []),
        ]),
        HotkeyScenario("unclaimed Space press, repeats and release pass", controlShiftSpace, [
            (.keyDown(kVK_Space), false, []),
            (.keyDown(kVK_Space, autorepeat: true), false, []),
            (.keyDown(kVK_Space, cs, autorepeat: true), false, []),
            (.keyUp(kVK_Space), false, []),
        ]),
        HotkeyScenario("claimed press, repeats and release are consumed with one down and one up", controlShiftSpace, [
            (.keyDown(kVK_Space, cs), true, [.down]),
            (.keyDown(kVK_Space, cs, autorepeat: true), true, []),
            (.keyDown(kVK_Space, cs, autorepeat: true), true, []),
            (.keyUp(kVK_Space, cs), true, [.up]),
        ]),
        HotkeyScenario("modifiers lifted before the key report the release once", controlShiftSpace, [
            (.keyDown(kVK_Space, cs), true, [.down]),
            (.flagsChanged(kVK_Shift, .maskControl), false, [.up]),
            (.keyDown(kVK_Space, .maskControl, autorepeat: true), true, []),
            (.flagsChanged(kVK_Control, []), false, []),
            (.keyUp(kVK_Space), true, []),
        ]),
        HotkeyScenario("an extra modifier passes", controlShiftSpace, [
            (.keyDown(kVK_Space, [.maskControl, .maskShift, .maskCommand]), false, []),
            (.keyUp(kVK_Space, [.maskControl, .maskShift, .maskCommand]), false, []),
        ]),
        HotkeyScenario("a missing modifier passes", controlShiftSpace, [
            (.keyDown(kVK_Space, .maskControl), false, []),
            (.keyUp(kVK_Space, .maskControl), false, []),
        ]),
        HotkeyScenario("the Fn flag is ignored", controlShiftSpace, [
            (.keyDown(kVK_Space, [.maskControl, .maskShift, .maskSecondaryFn]), true, [.down]),
            (.keyUp(kVK_Space, [.maskControl, .maskShift, .maskSecondaryFn]), true, [.up]),
        ]),
        HotkeyScenario("another key with the shortcut modifiers passes", controlShiftSpace, [
            (.keyDown(kVK_ANSI_A, cs), false, []),
            (.keyUp(kVK_ANSI_A, cs), false, []),
        ]),
        HotkeyScenario("an unclaimed press while held forgets the claim and keeps the hold", controlShiftSpace, [
            (.keyDown(kVK_Space, cs), true, [.down]),
            (.keyDown(kVK_Space), false, []),
            (.keyUp(kVK_Space), false, []),
            (.keyDown(kVK_Space, cs), true, []),
            (.keyUp(kVK_Space, cs), true, [.up]),
        ]),
        HotkeyScenario("a second fresh press while down is consumed silently", controlShiftSpace, [
            (.keyDown(kVK_Space, cs), true, [.down]),
            (.keyDown(kVK_Space, cs), true, []),
            (.keyUp(kVK_Space, cs), true, [.up]),
        ]),
        HotkeyScenario("a shortcut without modifiers lets Command and the others through", bareF5, [
            (.keyDown(kVK_F5, .maskCommand), false, []),
            (.keyUp(kVK_F5, .maskCommand), false, []),
            (.keyDown(kVK_F5, [.maskControl, .maskAlternate, .maskShift, .maskCommand, .maskSecondaryFn]), false, []),
            (.keyUp(kVK_F5), false, []),
        ]),
        HotkeyScenario("a shortcut without modifiers matches with Fn held", bareF5, [
            (.keyDown(kVK_F5, .maskSecondaryFn), true, [.down]),
            (.keyUp(kVK_F5, .maskSecondaryFn), true, [.up]),
        ]),
        HotkeyScenario("a shortcut with only Fn matches with or without Fn and nothing else", fnF5, [
            (.keyDown(kVK_F5), true, [.down]),
            (.keyUp(kVK_F5, .maskControl), true, [.up]),
            (.keyDown(kVK_F5, [.maskCommand, .maskControl]), false, []),
            (.keyUp(kVK_F5), false, []),
        ]),
    ]

    static let modifierChord: [HotkeyScenario] = [
        HotkeyScenario("chord events pass and a lifted modifier reports up", chord, [
            (.flagsChanged(kVK_Control, .maskControl), false, []),
            (.flagsChanged(kVK_Shift, cs), false, [.down]),
            (.flagsChanged(kVK_Shift, .maskControl), false, [.up]),
            (.flagsChanged(kVK_Control, []), false, []),
        ]),
        HotkeyScenario("an extra modifier cancels and blocks until every modifier lifts", chord, [
            (.flagsChanged(kVK_Shift, cs), false, [.down]),
            (.flagsChanged(kVK_Command, [.maskControl, .maskShift, .maskCommand]), false, [.cancel]),
            (.flagsChanged(kVK_Command, cs), false, []),
            (.flagsChanged(kVK_Shift, .maskControl), false, []),
            (.flagsChanged(kVK_Shift, cs), false, []),
            (.flagsChanged(kVK_Shift, .maskControl), false, []),
            (.flagsChanged(kVK_Control, []), false, []),
            (.flagsChanged(kVK_Control, .maskControl), false, []),
            (.flagsChanged(kVK_Shift, cs), false, [.down]),
        ]),
        HotkeyScenario("a key while held cancels and blocks until every modifier lifts", chord, [
            (.flagsChanged(kVK_Shift, cs), false, [.down]),
            (.keyDown(kVK_ANSI_A, cs), false, [.cancel]),
            (.keyUp(kVK_ANSI_A, cs), false, []),
            (.flagsChanged(kVK_Shift, .maskControl), false, []),
            (.flagsChanged(kVK_Shift, cs), false, []),
            (.flagsChanged(kVK_Control, .maskShift), false, []),
            (.flagsChanged(kVK_Shift, []), false, []),
            (.flagsChanged(kVK_Control, .maskControl), false, []),
            (.flagsChanged(kVK_Shift, cs), false, [.down]),
        ]),
        HotkeyScenario("a key under part of the chord blocks it", chord, [
            (.flagsChanged(kVK_Control, .maskControl), false, []),
            (.keyDown(kVK_ANSI_C, .maskControl), false, []),
            (.flagsChanged(kVK_Shift, cs), false, []),
            (.flagsChanged(kVK_Shift, .maskControl), false, []),
            (.flagsChanged(kVK_Control, []), false, []),
            (.flagsChanged(kVK_Control, .maskControl), false, []),
            (.flagsChanged(kVK_Shift, cs), false, [.down]),
        ]),
        HotkeyScenario("a key with no modifier held does not block", chord, [
            (.keyDown(kVK_ANSI_A), false, []),
            (.keyUp(kVK_ANSI_A), false, []),
            (.flagsChanged(kVK_Control, .maskControl), false, []),
            (.flagsChanged(kVK_Shift, cs), false, [.down]),
        ]),
        HotkeyScenario("the physical Fn key counts as an extra modifier until it lifts", chord, [
            (.flagsChanged(kVK_Function, fn), false, []),
            (.flagsChanged(kVK_Control, [.maskControl, .maskSecondaryFn]), false, []),
            (.flagsChanged(kVK_Shift, [.maskControl, .maskShift, .maskSecondaryFn]), false, []),
            (.flagsChanged(kVK_Function, cs), false, [.down]),
        ]),
        HotkeyScenario("the physical Fn key pressed while held cancels", chord, [
            (.flagsChanged(kVK_Shift, cs), false, [.down]),
            (.flagsChanged(kVK_Function, [.maskControl, .maskShift, .maskSecondaryFn]), false, [.cancel]),
            (.flagsChanged(kVK_Function, cs), false, []),
        ]),
        HotkeyScenario("the Fn flag of an arrow key does not count", chord, [
            (.keyDown(kVK_LeftArrow, fn), false, []),
            (.flagsChanged(kVK_Control, [.maskControl, .maskSecondaryFn]), false, []),
            (.flagsChanged(kVK_Shift, [.maskControl, .maskShift, .maskSecondaryFn]), false, [.down]),
        ]),
        HotkeyScenario("a modifier event without the Fn flag forgets the physical Fn key", chord, [
            (.flagsChanged(kVK_Function, fn), false, []),
            (.flagsChanged(kVK_Control, .maskControl), false, []),
            (.flagsChanged(kVK_Shift, cs), false, [.down]),
        ]),
    ]

    static let globeKey: [HotkeyScenario] = [
        HotkeyScenario("Globe press and release are consumed", globe, [
            (.flagsChanged(kVK_Function, fn), true, [.down]),
            (.flagsChanged(kVK_Function, []), true, [.up]),
        ]),
        HotkeyScenario("Fn held with Shift passes and starts nothing until Fn is released", globe, [
            (.flagsChanged(kVK_Shift, [.maskShift, .maskSecondaryFn]), false, []),
            (.fnMonitor([.function, .shift]), false, []),
            (.flagsChanged(kVK_Shift, fn), false, []),
            (.fnMonitor(.function), false, []),
            (.flagsChanged(kVK_Function, []), false, []),
            (.fnMonitor([]), false, []),
        ]),
        HotkeyScenario("Command and Globe pass and start nothing, then bare Globe works", globe, [
            (.flagsChanged(kVK_Command, .maskCommand), false, []),
            (.flagsChanged(kVK_Function, [.maskCommand, .maskSecondaryFn]), false, []),
            (.fnMonitor([.command, .function]), false, []),
            (.flagsChanged(kVK_Function, .maskCommand), false, []),
            (.fnMonitor(.command), false, []),
            (.flagsChanged(kVK_Command, []), false, []),
            (.fnMonitor([]), false, []),
            (.flagsChanged(kVK_Function, fn), true, [.down]),
            (.fnMonitor(.function), false, []),
            (.flagsChanged(kVK_Function, []), true, [.up]),
            (.fnMonitor([]), false, []),
        ]),
        HotkeyScenario("a modifier event without the Fn flag passes while Globe is up", globe, [
            (.flagsChanged(kVK_Shift, .maskShift), false, []),
            (.flagsChanged(kVK_Shift, []), false, []),
        ]),
        HotkeyScenario("a key on the Fn layer passes", globe, [
            (.keyDown(kVK_LeftArrow, fn), false, []),
            (.keyUp(kVK_LeftArrow, fn), false, []),
        ]),
        HotkeyScenario("the monitor reports Fn pressed and released alone", globe, [
            (.fnMonitor(.function), false, [.down]),
            (.fnMonitor([]), false, [.up]),
        ]),
        HotkeyScenario("the monitor ignores Fn pressed with another modifier", globe, [
            (.fnMonitor([.function, .shift]), false, []),
            (.fnMonitor(.shift), false, []),
            (.fnMonitor([]), false, []),
        ]),
        HotkeyScenario("the monitor reports the release after a modifier joins the held Fn", globe, [
            (.fnMonitor(.function), false, [.down]),
            (.fnMonitor([.function, .command]), false, []),
            (.fnMonitor(.command), false, [.up]),
        ]),
        HotkeyScenario("tap first then monitor: one down and one up", globe, [
            (.flagsChanged(kVK_Function, fn), true, [.down]),
            (.fnMonitor(.function), false, []),
            (.flagsChanged(kVK_Function, []), true, [.up]),
            (.fnMonitor([]), false, []),
        ]),
        HotkeyScenario("monitor first then tap: one down and one up, tap events pass", globe, [
            (.fnMonitor(.function), false, [.down]),
            (.flagsChanged(kVK_Function, fn), false, []),
            (.fnMonitor([]), false, [.up]),
            (.flagsChanged(kVK_Function, []), false, []),
        ]),
        HotkeyScenario("repeated monitor notifications around the tap report one down and one up", globe, [
            (.fnMonitor(.function), false, [.down]),
            (.fnMonitor(.function), false, []),
            (.flagsChanged(kVK_Function, fn), false, []),
            (.fnMonitor(.function), false, []),
            (.flagsChanged(kVK_Function, []), false, [.up]),
            (.fnMonitor([]), false, []),
            (.fnMonitor([]), false, []),
        ] + freshGlobePressWithMonitor),
        HotkeyScenario("Shift before Fn, released first, starts nothing until Fn is released", globe, [
            (.flagsChanged(kVK_Shift, .maskShift), false, []),
            (.flagsChanged(kVK_Function, shiftFn), false, []),
            (.flagsChanged(kVK_Shift, fn), false, []),
            (.flagsChanged(kVK_Function, []), false, []),
        ] + freshGlobePress),
        HotkeyScenario("Shift before Fn, released last, starts nothing", globe, [
            (.flagsChanged(kVK_Shift, .maskShift), false, []),
            (.flagsChanged(kVK_Function, shiftFn), false, []),
            (.flagsChanged(kVK_Function, .maskShift), false, []),
            (.flagsChanged(kVK_Shift, []), false, []),
        ] + freshGlobePress),
        HotkeyScenario("Shift joining the held Globe on the tap alone cancels until Fn is released", globe, [
            (.flagsChanged(kVK_Function, fn), true, [.down]),
            (.flagsChanged(kVK_Shift, shiftFn), false, [.cancel]),
            (.flagsChanged(kVK_Shift, fn), false, []),
            (.flagsChanged(kVK_Function, []), false, []),
        ] + freshGlobePress),
        HotkeyScenario("Shift joining the held Globe and outlasting it cancels once", globe, [
            (.flagsChanged(kVK_Function, fn), true, [.down]),
            (.flagsChanged(kVK_Shift, shiftFn), false, [.cancel]),
            (.flagsChanged(kVK_Function, .maskShift), false, []),
            (.flagsChanged(kVK_Shift, []), false, []),
        ] + freshGlobePress),
        HotkeyScenario("Shift joining the held Globe with the monitor cancels until Fn is released", globe, [
            (.flagsChanged(kVK_Function, fn), true, [.down]),
            (.fnMonitor(.function), false, []),
            (.flagsChanged(kVK_Shift, shiftFn), false, [.cancel]),
            (.fnMonitor([.function, .shift]), false, []),
            (.flagsChanged(kVK_Shift, fn), false, []),
            (.fnMonitor(.function), false, []),
            (.flagsChanged(kVK_Function, []), false, []),
            (.fnMonitor([]), false, []),
        ] + freshGlobePressWithMonitor),
        HotkeyScenario("Shift joining the held Globe with the monitor and outlasting it cancels once", globe, [
            (.flagsChanged(kVK_Function, fn), true, [.down]),
            (.fnMonitor(.function), false, []),
            (.flagsChanged(kVK_Shift, shiftFn), false, [.cancel]),
            (.fnMonitor([.function, .shift]), false, []),
            (.flagsChanged(kVK_Function, .maskShift), false, []),
            (.fnMonitor(.shift), false, []),
            (.flagsChanged(kVK_Shift, []), false, []),
            (.fnMonitor([]), false, []),
        ] + freshGlobePressWithMonitor),
        HotkeyScenario("Shift joining a Globe press the monitor reported first cancels it", globe, [
            (.fnMonitor(.function), false, [.down]),
            (.flagsChanged(kVK_Function, fn), false, []),
            (.flagsChanged(kVK_Shift, shiftFn), false, [.cancel]),
            (.fnMonitor([.function, .shift]), false, []),
            (.flagsChanged(kVK_Shift, fn), false, []),
            (.fnMonitor(.function), false, []),
            (.flagsChanged(kVK_Function, []), false, []),
            (.fnMonitor([]), false, []),
        ] + freshGlobePressWithMonitor),
        HotkeyScenario("Control lifted from a held Control and Globe releases once", controlGlobe, [
            (.flagsChanged(kVK_Control, .maskControl), false, []),
            (.flagsChanged(kVK_Function, [.maskControl, .maskSecondaryFn]), true, [.down]),
            (.flagsChanged(kVK_Control, fn), false, [.up]),
            (.flagsChanged(kVK_Control, [.maskControl, .maskSecondaryFn]), false, []),
            (.flagsChanged(kVK_Function, .maskControl), false, []),
            (.pause, false, []),
            (.flagsChanged(kVK_Function, [.maskControl, .maskSecondaryFn]), true, [.down]),
            (.flagsChanged(kVK_Function, .maskControl), true, [.up]),
        ]),
        HotkeyScenario("Control lifted before Fn from Control and Globe lets other apps see Fn released", controlGlobe, [
            (.flagsChanged(kVK_Control, .maskControl), false, []),
            (.flagsChanged(kVK_Function, [.maskControl, .maskSecondaryFn]), true, [.down]),
            (.flagsChanged(kVK_Control, fn), false, [.up]),
            (.flagsChanged(kVK_Function, []), false, []),
            (.pause, false, []),
        ]),
        HotkeyScenario("a genuine double tap and the stop press report every press", globe, [
            (.flagsChanged(kVK_Function, fn), true, [.down]),
            (.flagsChanged(kVK_Function, []), true, [.up]),
            (.flagsChanged(kVK_Function, fn), true, [.down]),
            (.flagsChanged(kVK_Function, []), true, [.up]),
            (.flagsChanged(kVK_Function, fn), true, [.down]),
            (.flagsChanged(kVK_Function, []), true, [.up]),
        ]),
        HotkeyScenario("keys on the Fn layer pass while Globe is held and keep the hold", globe, [
            (.flagsChanged(kVK_Function, fn), true, [.down]),
            (.keyDown(kVK_LeftArrow, fn), false, []),
            (.keyUp(kVK_LeftArrow, fn), false, []),
            (.keyDown(kVK_F5, fn), false, []),
            (.keyUp(kVK_F5, fn), false, []),
            (.flagsChanged(kVK_Function, []), true, [.up]),
        ]),
        HotkeyScenario("keys carrying the Fn flag pass while Globe is up and start nothing", globe, [
            (.keyDown(kVK_LeftArrow, fn), false, []),
            (.keyUp(kVK_LeftArrow, fn), false, []),
            (.keyDown(kVK_F5, fn), false, []),
            (.keyUp(kVK_F5, fn), false, []),
        ] + freshGlobePress),
    ]

    /// After a pause, a bare Globe press and release on the tap alone, claimed only when nothing is held or blocked.
    private static let freshGlobePress: [HotkeyScenario.Line] = [
        (.pause, false, []),
        (.flagsChanged(kVK_Function, fn), true, [.down]),
        (.flagsChanged(kVK_Function, []), true, [.up]),
    ]

    /// The same press seen by the tap and then by the Fn/Globe key monitors.
    private static let freshGlobePressWithMonitor: [HotkeyScenario.Line] = [
        (.pause, false, []),
        (.flagsChanged(kVK_Function, fn), true, [.down]),
        (.fnMonitor(.function), false, []),
        (.flagsChanged(kVK_Function, []), true, [.up]),
        (.fnMonitor([]), false, []),
    ]

    static let capture: [HotkeyScenario] = [
        HotkeyScenario("capture passes every event and cancels a held hotkey", controlShiftSpace, [
            (.keyDown(kVK_Space, cs), true, [.down]),
            (.beginCapture, false, [.cancel]),
            (.keyUp(kVK_Space, cs), false, []),
            (.keyDown(kVK_Space, cs), false, []),
            (.keyUp(kVK_Space, cs), false, []),
            (.endCapture(held: []), false, []),
            (.keyDown(kVK_Space, cs), true, [.down]),
        ]),
        HotkeyScenario("beginning capture twice cancels once", controlShiftSpace, [
            (.keyDown(kVK_Space, cs), true, [.down]),
            (.beginCapture, false, [.cancel]),
            (.beginCapture, false, []),
        ]),
        HotkeyScenario("residual modifiers do not block a key shortcut", controlShiftSpace, [
            (.beginCapture, false, []),
            (.endCapture(held: .maskControl), false, []),
            (.keyDown(kVK_Space, cs), true, [.down]),
        ]),
        HotkeyScenario("residual modifiers block the chord until every modifier lifts", chord, [
            (.beginCapture, false, []),
            (.flagsChanged(kVK_Control, .maskControl), false, []),
            (.flagsChanged(kVK_Shift, cs), false, []),
            (.endCapture(held: cs), false, []),
            (.flagsChanged(kVK_Shift, .maskControl), false, []),
            (.flagsChanged(kVK_Shift, cs), false, []),
            (.flagsChanged(kVK_Shift, .maskControl), false, []),
            (.flagsChanged(kVK_Control, []), false, []),
            (.flagsChanged(kVK_Control, .maskControl), false, []),
            (.flagsChanged(kVK_Shift, cs), false, [.down]),
        ]),
        HotkeyScenario("a residual Fn alone does not block the chord", chord, [
            (.beginCapture, false, []),
            (.endCapture(held: fn), false, []),
            (.flagsChanged(kVK_Control, .maskControl), false, []),
            (.flagsChanged(kVK_Shift, cs), false, [.down]),
        ]),
        HotkeyScenario("ending a capture never begun changes nothing", chord, [
            (.endCapture(held: cs), false, []),
            (.flagsChanged(kVK_Shift, cs), false, [.down]),
        ]),
        HotkeyScenario("capture forgets the physical Fn key", chord, [
            (.flagsChanged(kVK_Function, fn), false, []),
            (.beginCapture, false, []),
            (.endCapture(held: []), false, []),
            (.flagsChanged(kVK_Control, [.maskControl, .maskSecondaryFn]), false, []),
            (.flagsChanged(kVK_Shift, [.maskControl, .maskShift, .maskSecondaryFn]), false, [.down]),
        ]),
        HotkeyScenario("the monitor is ignored during capture", globe, [
            (.beginCapture, false, []),
            (.fnMonitor(.function), false, []),
            (.endCapture(held: []), false, []),
            (.fnMonitor([]), false, []),
            (.fnMonitor(.function), false, [.down]),
        ]),
        HotkeyScenario("capture cancels and forgets a monitor Fn press", globe, [
            (.fnMonitor(.function), false, [.down]),
            (.beginCapture, false, [.cancel]),
            (.endCapture(held: []), false, []),
            (.fnMonitor([]), false, []),
        ]),
    ]

    static let tapReset: [HotkeyScenario] = [
        HotkeyScenario("a tap reset while held reports up and forgets the claim", controlShiftSpace, [
            (.keyDown(kVK_Space, cs), true, [.down]),
            (.tapReset, false, [.up]),
            (.keyDown(kVK_Space, cs, autorepeat: true), false, []),
            (.keyUp(kVK_Space, cs), false, []),
        ]),
        HotkeyScenario("a tap reset while up reports nothing", controlShiftSpace, [
            (.tapReset, false, []),
        ]),
        HotkeyScenario("a tap reset while the chord is held cancels it", chord, [
            (.flagsChanged(kVK_Shift, cs), false, [.down]),
            (.tapReset, false, [.cancel]),
            (.flagsChanged(kVK_Shift, .maskControl), false, []),
        ]),
        HotkeyScenario("a tap reset unblocks the chord", chord, [
            (.flagsChanged(kVK_Control, .maskControl), false, []),
            (.keyDown(kVK_ANSI_C, .maskControl), false, []),
            (.tapReset, false, []),
            (.flagsChanged(kVK_Shift, cs), false, [.down]),
        ]),
        HotkeyScenario("a tap reset forgets the physical Fn key", chord, [
            (.flagsChanged(kVK_Function, fn), false, []),
            (.tapReset, false, []),
            (.flagsChanged(kVK_Control, [.maskControl, .maskSecondaryFn]), false, []),
            (.flagsChanged(kVK_Shift, [.maskControl, .maskShift, .maskSecondaryFn]), false, [.down]),
        ]),
        HotkeyScenario("a tap reset keeps the monitor Fn press", globe, [
            (.fnMonitor(.function), false, [.down]),
            (.tapReset, false, [.up]),
            (.fnMonitor(.function), false, []),
        ]),
    ]

    /// A new shortcut cancels a hold in progress.
    static let rebinding: [HotkeyScenario] = [
        HotkeyScenario("rebinding while held cancels the hold and the new key starts a fresh one", bareF5, [
            (.keyDown(kVK_F5), true, [.down]),
            (.setHotkey(keyCode: kVK_F6, []), false, [.cancel]),
            (.keyUp(kVK_F5), false, []),
            (.keyDown(kVK_F6), true, [.down]),
            (.keyUp(kVK_F6), true, [.up]),
        ]),
        HotkeyScenario("rebinding a held key shortcut to a chord cancels it at once", bareF5, [
            (.keyDown(kVK_F5), true, [.down]),
            (.setHotkey(keyCode: nil, cs), false, [.cancel]),
            (.flagsChanged(kVK_Control, .maskControl), false, []),
        ]),
        HotkeyScenario("rebinding unblocks the chord", chord, [
            (.flagsChanged(kVK_Control, .maskControl), false, []),
            (.keyDown(kVK_ANSI_C, .maskControl), false, []),
            (.setHotkey(keyCode: nil, cs), false, []),
            (.flagsChanged(kVK_Shift, cs), false, [.down]),
        ]),
        HotkeyScenario("a rejected shortcut leaves the chord blocked", chord, [
            (.flagsChanged(kVK_Control, .maskControl), false, []),
            (.keyDown(kVK_ANSI_C, .maskControl), false, []),
            (.setHotkey(keyCode: nil, .maskCommand), false, []),
            (.flagsChanged(kVK_Shift, cs), false, []),
        ]),
        HotkeyScenario("rebinding away from Globe cancels the hold and forgets the monitor Fn press", globe, [
            (.fnMonitor(.function), false, [.down]),
            (.setHotkey(keyCode: kVK_F5, []), false, [.cancel]),
            (.fnMonitor([]), false, []),
            (.keyUp(kVK_F5), false, []),
            (.keyDown(kVK_F5), true, [.down]),
            (.keyUp(kVK_F5), true, [.up]),
        ]),
    ]
}
