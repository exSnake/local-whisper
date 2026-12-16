import Carbon.HIToolbox
import CoreGraphics
import Testing
@testable import Sottovoce

/// Plays the scripts of `HotkeyScenarios` through `HotkeyManager` and checks, step by step,
/// whether each tap event is consumed and which callbacks fire.
struct HotkeyManagerEventTests {
    @Test(arguments: HotkeyScenarios.keyShortcut)
    func keyShortcut(_ scenario: HotkeyScenario) async {
        await play(scenario)
    }

    @Test(arguments: HotkeyScenarios.modifierChord)
    func modifierChord(_ scenario: HotkeyScenario) async {
        await play(scenario)
    }

    @Test(arguments: HotkeyScenarios.commandOption)
    func commandOption(_ scenario: HotkeyScenario) async {
        let replay = await play(scenario)
        if let recordings = scenario.recordings {
            #expect(replay.starts == recordings.starts, "recordings started")
            #expect(replay.isRecording == recordings.runningAtEnd, "recording running at the end")
        }
        #expect(!replay.hasPendingDeadline, "a gesture timer is left pending")
    }

    @Test(arguments: HotkeyScenarios.commandOptionMatrix)
    func commandOptionMatrix(_ scenario: HotkeyScenario) async {
        await commandOption(scenario)
    }

    @Test(arguments: HotkeyScenarios.globeKey)
    func globeKey(_ scenario: HotkeyScenario) async {
        var replay = await play(scenario)
        let nothingLeft = replay.letTheTapWindowPass()
        #expect(nothingLeft, "a recording is left latched or held")
    }

    @Test(arguments: HotkeyScenarios.capture)
    func capture(_ scenario: HotkeyScenario) async {
        await play(scenario)
    }

    @Test(arguments: HotkeyScenarios.tapReset)
    func tapReset(_ scenario: HotkeyScenario) async {
        await play(scenario)
    }

    @Test(arguments: HotkeyScenarios.rebinding)
    func rebinding(_ scenario: HotkeyScenario) async {
        await play(scenario)
    }

    /// Every combination of Control, Option, Shift, Command and Fn on a Space press, against each
    /// required set: the four modifiers must be exactly the required ones and Fn is ignored.
    @Test(arguments: [
        [], .maskSecondaryFn, .maskCommand, [.maskControl, .maskShift], [.maskAlternate, .maskCommand],
        [.maskSecondaryFn, .maskCommand], [.maskControl, .maskAlternate, .maskShift, .maskCommand],
        [.maskControl, .maskAlternate, .maskShift, .maskCommand, .maskSecondaryFn],
    ] as [CGEventFlags])
    @MainActor
    func spacePressMatchesTheRequiredModifiers(_ required: CGEventFlags) {
        let store = IsolatedDefaults()
        let manager = HotkeyManager(store: ShortcutStore(defaults: store.defaults))
        manager.setHotkey(keyCode: UInt16(kVK_Space), modifiers: required)
        let four: CGEventFlags = [.maskControl, .maskAlternate, .maskShift, .maskCommand]
        let candidates: [CGEventFlags] = [.maskControl, .maskAlternate, .maskShift, .maskCommand, .maskSecondaryFn]

        for combination in 0..<32 {
            let flags = candidates.enumerated().reduce(into: CGEventFlags()) { flags, candidate in
                if combination & (1 << candidate.offset) != 0 { flags.insert(candidate.element) }
            }
            let matches = flags.intersection(four) == required.intersection(four)

            #expect(manager.handleEvent(KeyEvents.keyDown(kVK_Space, flags)) == matches, "flags \(flags.rawValue)")
            #expect(manager.handleEvent(KeyEvents.keyUp(kVK_Space, flags)) == matches, "flags \(flags.rawValue)")
        }
    }

    /// Plays `scenario` and returns its callbacks replayed through a gesture. An app fed only the events
    /// that pass must never see a released modifier as held, and keeps no recording at each pause and at the end.
    @MainActor
    @discardableResult
    private func play(_ scenario: HotkeyScenario) async -> GestureReplay {
        let store = IsolatedDefaults()
        ShortcutStore(defaults: store.defaults).save(scenario.shortcut)
        let held = HeldModifiers()
        let manager = HotkeyManager(store: ShortcutStore(defaults: store.defaults), modifierFlags: { held.flags })
        manager.loadSavedHotkey()
        let callbacks = HotkeyCallbacks(observing: manager)
        let downstream = DownstreamListener()
        var replay = GestureReplay(modifierOnly: scenario.shortcut.keyCode == nil)

        for (index, line) in scenario.lines.enumerated() {
            if case .hold = line.step {
                replay.hold()
            }
            if case .pause = line.step {
                let nothingLeft = replay.letTheTapWindowPass()
                #expect(nothingLeft, "step \(index + 1): a recording is left latched or held")
                #expect(downstream.leavesNoRecordingOnceFnIsUp(), "step \(index + 1): another app is left recording")
            }
            let before = callbacks.received.count
            let consumed = await apply(line.step, to: manager, held: held, downstream: downstream)
            let fired = Array(await callbacks.settled().dropFirst(before))

            #expect(consumed == line.consumed, "step \(index + 1): \(line.step)")
            if scenario.checksCallbacks {
                #expect(fired == line.fires, "step \(index + 1): \(line.step)")
            }
            let stale = downstream.releasedModifiersStillShown
            #expect(stale.isEmpty, "step \(index + 1): another app sees released modifiers \(stale.rawValue) as held")
            replay.play(fired)
        }
        #expect(downstream.leavesNoRecordingOnceFnIsUp(), "another app is left recording")
        return replay
    }

    @MainActor
    private func apply(
        _ step: HotkeyStep, to manager: HotkeyManager, held: HeldModifiers, downstream: DownstreamListener
    ) async -> Bool {
        if let event = tapEvent(for: step) {
            let consumed = manager.handleEvent(event)
            await downstream.receive(event, consumed: consumed)
            return consumed
        }
        switch step {
        case .fnMonitor(let flags):
            manager.handleFnKeyFlags(flags)
        case .beginCapture:
            manager.beginShortcutCapture()
        case .endCapture(let flags):
            held.flags = flags
            manager.endShortcutCapture()
        case .tapReset:
            manager.resetHeldState()
        case .stopMonitoring:
            manager.stop()
        case .setHotkey(let keyCode, let modifiers):
            manager.setHotkey(keyCode: keyCode.map(UInt16.init), modifiers: modifiers)
        case .keyDown, .keyUp, .flagsChanged, .pause, .hold:
            break
        }
        return false
    }

    private func tapEvent(for step: HotkeyStep) -> CGEvent? {
        switch step {
        case .keyDown(let keyCode, let flags, let autorepeat):
            return KeyEvents.keyDown(keyCode, flags, autorepeat: autorepeat)
        case .keyUp(let keyCode, let flags):
            return KeyEvents.keyUp(keyCode, flags)
        case .flagsChanged(let keyCode, let flags):
            return KeyEvents.flagsChanged(keyCode, flags)
        default:
            return nil
        }
    }
}
