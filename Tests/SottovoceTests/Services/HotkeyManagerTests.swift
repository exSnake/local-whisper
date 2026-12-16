import Carbon.HIToolbox
import CoreGraphics
import Testing
@testable import Sottovoce

@MainActor
struct HotkeyManagerTests {
    private let store = IsolatedDefaults()
    private let controlShift: CGEventFlags = [.maskControl, .maskShift]

    // MARK: Saved shortcut

    @Test func defaultShortcutIsControlShiftSpace() {
        let manager = HotkeyManager(store: ShortcutStore(defaults: store.defaults))
        manager.loadSavedHotkey()
        #expect(manager.keyCode == UInt16(kVK_Space))
        #expect(manager.modifiers == controlShift)
        #expect(manager.shortcutString == "⌃⇧Space")
    }

    @Test func setHotkeyPersistsKeyAndModifiers() {
        let manager = HotkeyManager(store: ShortcutStore(defaults: store.defaults))
        manager.setHotkey(keyCode: UInt16(kVK_F5), modifiers: .maskCommand)

        #expect(store.defaults.integer(forKey: "hotkeyKeyCode") == kVK_F5)
        #expect(store.defaults.object(forKey: "hotkeyModifiers") as? UInt64 == CGEventFlags.maskCommand.rawValue)

        let reloaded = HotkeyManager(store: ShortcutStore(defaults: store.defaults))
        reloaded.loadSavedHotkey()
        #expect(reloaded.keyCode == UInt16(kVK_F5))
        #expect(reloaded.modifiers == .maskCommand)
    }

    @Test func modifierOnlyShortcutIsSavedWithTheReservedKeyCode() {
        let manager = HotkeyManager(store: ShortcutStore(defaults: store.defaults))
        manager.setHotkey(keyCode: nil, modifiers: controlShift)

        #expect(Shortcut.modifierOnlyStorageValue == 65_535)
        #expect(store.defaults.integer(forKey: "hotkeyKeyCode") == 65_535)

        let reloaded = HotkeyManager(store: ShortcutStore(defaults: store.defaults))
        reloaded.loadSavedHotkey()
        #expect(reloaded.keyCode == nil)
        #expect(reloaded.modifiers == controlShift)
        #expect(reloaded.shortcutString == "⌃⇧")
    }

    @Test func modifierOnlyShortcutWithOneModifierIsRejected() {
        let manager = HotkeyManager(store: ShortcutStore(defaults: store.defaults))
        manager.setHotkey(keyCode: nil, modifiers: .maskCommand)

        #expect(manager.keyCode == UInt16(kVK_Space))
        #expect(manager.modifiers == controlShift)
        #expect(store.defaults.object(forKey: "hotkeyKeyCode") == nil)
    }

    @Test func savedInvalidModifierOnlyShortcutFallsBackToTheDefault() {
        store.defaults.set(Shortcut.modifierOnlyStorageValue, forKey: "hotkeyKeyCode")
        store.defaults.set(CGEventFlags.maskShift.rawValue, forKey: "hotkeyModifiers")

        let manager = HotkeyManager(store: ShortcutStore(defaults: store.defaults))
        manager.loadSavedHotkey()

        #expect(manager.keyCode == UInt16(kVK_Space))
        #expect(manager.modifiers == controlShift)
    }

    @Test func savedKeyCodeOutOfRangeKeepsTheCurrentKey() {
        store.defaults.set(70_000, forKey: "hotkeyKeyCode")
        store.defaults.set(CGEventFlags.maskCommand.rawValue, forKey: "hotkeyModifiers")

        let manager = HotkeyManager(store: ShortcutStore(defaults: store.defaults))
        manager.loadSavedHotkey()

        #expect(manager.keyCode == UInt16(kVK_Space))
        #expect(manager.modifiers == .maskCommand)
    }

    @Test func savedKeyWithoutModifiersKeepsTheDefaultModifiers() {
        store.defaults.set(kVK_F6, forKey: "hotkeyKeyCode")

        let manager = HotkeyManager(store: ShortcutStore(defaults: store.defaults))
        manager.loadSavedHotkey()

        #expect(manager.keyCode == UInt16(kVK_F6))
        #expect(manager.modifiers == controlShift)
    }

    @Test func malformedSavedKeyCodeKeepsTheKeyAlreadySet() {
        let manager = HotkeyManager(store: ShortcutStore(defaults: store.defaults))
        manager.setHotkey(keyCode: UInt16(kVK_F5), modifiers: .maskCommand)
        store.defaults.set(-1, forKey: "hotkeyKeyCode")
        store.defaults.set(CGEventFlags.maskAlternate.rawValue, forKey: "hotkeyModifiers")

        manager.loadSavedHotkey()

        #expect(manager.keyCode == UInt16(kVK_F5))
        #expect(manager.modifiers == .maskAlternate)
    }

    @Test func savedValuesOfAnotherTypeAreIgnored() {
        store.defaults.set("49", forKey: "hotkeyKeyCode")
        store.defaults.set("1", forKey: "hotkeyModifiers")

        let manager = HotkeyManager(store: ShortcutStore(defaults: store.defaults))
        manager.loadSavedHotkey()

        #expect(manager.keyCode == UInt16(kVK_Space))
        #expect(manager.modifiers == controlShift)
    }

    @Test func savedModifierOnlyCodeWithoutModifiersUsesTheDefaultModifiers() {
        store.defaults.set(65_535, forKey: "hotkeyKeyCode")

        let manager = HotkeyManager(store: ShortcutStore(defaults: store.defaults))
        manager.loadSavedHotkey()

        #expect(manager.keyCode == nil)
        #expect(manager.modifiers == controlShift)
        #expect(manager.shortcutString == "⌃⇧")
    }

    // MARK: Shortcut text

    @Test func shortcutStringListsModifiersInMenuOrder() {
        let manager = HotkeyManager(store: ShortcutStore(defaults: store.defaults))
        manager.setHotkey(keyCode: UInt16(kVK_Return), modifiers: [.maskCommand, .maskShift, .maskAlternate, .maskControl])
        #expect(manager.shortcutString == "⌃⌥⇧⌘Return")
        manager.setHotkey(keyCode: UInt16(kVK_F12), modifiers: [])
        #expect(manager.shortcutString == "F12")
        manager.setHotkey(keyCode: UInt16(kVK_Escape), modifiers: [.maskSecondaryFn, .maskCommand])
        #expect(manager.shortcutString == "Globe⌘Esc")
        manager.setHotkey(keyCode: UInt16(kVK_Space), modifiers: [.maskCommand, .maskShift, .maskAlternate, .maskControl, .maskSecondaryFn])
        #expect(manager.shortcutString == "Globe⌃⌥⇧⌘Space")
    }

    @Test func namedKeysShowTheirNames() {
        let named: [(keyCode: Int, shown: String)] = [
            (kVK_Space, "Space"), (kVK_Return, "Return"), (kVK_Tab, "Tab"), (kVK_Escape, "Esc"),
            (kVK_F1, "F1"), (kVK_F2, "F2"), (kVK_F3, "F3"), (kVK_F4, "F4"),
            (kVK_F5, "F5"), (kVK_F6, "F6"), (kVK_F7, "F7"), (kVK_F8, "F8"),
            (kVK_F9, "F9"), (kVK_F10, "F10"), (kVK_F11, "F11"), (kVK_F12, "F12"),
        ]
        let manager = HotkeyManager(store: ShortcutStore(defaults: store.defaults))
        for key in named {
            manager.setHotkey(keyCode: UInt16(key.keyCode), modifiers: .maskCommand)
            #expect(manager.shortcutString == "⌘" + key.shown)
        }
    }

    @Test func settingsPresetsSurviveSaveAndReload() {
        let presets: [(keyCode: UInt16?, modifiers: CGEventFlags, shown: String)] = [
            (UInt16(kVK_Space), [.maskControl, .maskShift], "⌃⇧Space"),
            (UInt16(kVK_Space), [.maskAlternate], "⌥Space"),
            (UInt16(kVK_F5), [], "F5"),
            (nil, [.maskAlternate, .maskCommand], "⌥⌘"),
            (nil, [.maskControl, .maskAlternate, .maskShift, .maskCommand], "⌃⌥⇧⌘"),
        ]
        for preset in presets {
            let store = IsolatedDefaults()
            HotkeyManager(store: ShortcutStore(defaults: store.defaults)).setHotkey(keyCode: preset.keyCode, modifiers: preset.modifiers)

            let reloaded = HotkeyManager(store: ShortcutStore(defaults: store.defaults))
            reloaded.loadSavedHotkey()
            #expect(reloaded.keyCode == preset.keyCode)
            #expect(reloaded.modifiers == preset.modifiers)
            #expect(reloaded.shortcutString == preset.shown)
        }
    }

    @Test(arguments: [kVK_Function, 179])
    func bothGlobeKeyCodesReloadAndShowAsAGlobe(_ keyCode: Int) {
        store.defaults.set(keyCode, forKey: "hotkeyKeyCode")
        store.defaults.set(UInt64(0), forKey: "hotkeyModifiers")
        let manager = HotkeyManager(store: ShortcutStore(defaults: store.defaults))
        manager.loadSavedHotkey()

        #expect(manager.keyCode == UInt16(keyCode))
        #expect(manager.modifiers.isEmpty)
        #expect(manager.shortcutString == "Globe")
    }

    @Test func globeKeyIsShownAsAGlobe() {
        let manager = globeManager()
        #expect(manager.shortcutString == "Globe")
    }

    // MARK: Key shortcut events

    @Test func pressWithTheShortcutModifiersIsConsumedAndReported() async {
        let manager = HotkeyManager(store: ShortcutStore(defaults: store.defaults))
        let callbacks = HotkeyCallbacks(observing: manager)

        #expect(manager.handleEvent(KeyEvents.keyDown(kVK_Space, controlShift)))
        #expect(manager.handleEvent(KeyEvents.keyUp(kVK_Space, controlShift)))
        #expect(await callbacks.settled() == [.down, .up])
    }

    @Test func pressWithoutTheModifiersPassesThroughAndSoDoesItsRelease() async {
        let manager = HotkeyManager(store: ShortcutStore(defaults: store.defaults))
        let callbacks = HotkeyCallbacks(observing: manager)

        #expect(!manager.handleEvent(KeyEvents.keyDown(kVK_Space)))
        #expect(!manager.handleEvent(KeyEvents.keyUp(kVK_Space, controlShift)))
        #expect(await callbacks.settled() == [])
    }

    @Test func pressWithAnExtraModifierPassesThrough() async {
        let manager = HotkeyManager(store: ShortcutStore(defaults: store.defaults))
        let callbacks = HotkeyCallbacks(observing: manager)

        #expect(!manager.handleEvent(KeyEvents.keyDown(kVK_Space, [.maskControl, .maskShift, .maskCommand])))
        #expect(await callbacks.settled() == [])
    }

    @Test func fnFlagDoesNotSpoilAMatch() {
        let manager = HotkeyManager(store: ShortcutStore(defaults: store.defaults))
        #expect(manager.handleEvent(KeyEvents.keyDown(kVK_Space, [.maskControl, .maskShift, .maskSecondaryFn])))
    }

    @Test func otherKeysWithTheSameModifiersPassThrough() {
        let manager = HotkeyManager(store: ShortcutStore(defaults: store.defaults))
        #expect(!manager.handleEvent(KeyEvents.keyDown(kVK_ANSI_A, controlShift)))
        #expect(!manager.handleEvent(KeyEvents.keyUp(kVK_ANSI_A, controlShift)))
    }

    @Test func releaseIsConsumedWhenItsPressWasEvenWithoutModifiers() async {
        let manager = HotkeyManager(store: ShortcutStore(defaults: store.defaults))
        let callbacks = HotkeyCallbacks(observing: manager)

        _ = manager.handleEvent(KeyEvents.keyDown(kVK_Space, controlShift))
        #expect(manager.handleEvent(KeyEvents.keyUp(kVK_Space)))
        #expect(await callbacks.settled() == [.down, .up])
    }

    @Test func autorepeatIsConsumedOnlyWhenTheFreshPressWas() {
        let manager = HotkeyManager(store: ShortcutStore(defaults: store.defaults))

        #expect(!manager.handleEvent(KeyEvents.keyDown(kVK_Space, controlShift, autorepeat: true)))
        _ = manager.handleEvent(KeyEvents.keyDown(kVK_Space, controlShift))
        #expect(manager.handleEvent(KeyEvents.keyDown(kVK_Space, [], autorepeat: true)))
        _ = manager.handleEvent(KeyEvents.keyUp(kVK_Space))
        #expect(!manager.handleEvent(KeyEvents.keyDown(kVK_Space, controlShift, autorepeat: true)))
    }

    @Test func secondFreshPressWhileDownIsConsumedButNotReportedAgain() async {
        let manager = HotkeyManager(store: ShortcutStore(defaults: store.defaults))
        let callbacks = HotkeyCallbacks(observing: manager)

        _ = manager.handleEvent(KeyEvents.keyDown(kVK_Space, controlShift))
        #expect(manager.handleEvent(KeyEvents.keyDown(kVK_Space, controlShift)))
        #expect(await callbacks.settled() == [.down])
    }

    @Test func releasingTheModifiersFirstReportsTheReleaseOnce() async {
        let manager = HotkeyManager(store: ShortcutStore(defaults: store.defaults))
        let callbacks = HotkeyCallbacks(observing: manager)

        _ = manager.handleEvent(KeyEvents.keyDown(kVK_Space, controlShift))
        #expect(!manager.handleEvent(KeyEvents.flagsChanged(kVK_Shift, .maskControl)))
        #expect(await callbacks.settled() == [.down, .up])
        #expect(manager.handleEvent(KeyEvents.keyUp(kVK_Space, .maskControl)))
        #expect(await callbacks.settled() == [.down, .up])
    }

    @Test func unclaimedPressRepeatAndReleaseAllPassThroughSilently() async {
        let manager = HotkeyManager(store: ShortcutStore(defaults: store.defaults))
        let callbacks = HotkeyCallbacks(observing: manager)

        #expect(!manager.handleEvent(KeyEvents.keyDown(kVK_Space)))
        #expect(!manager.handleEvent(KeyEvents.keyDown(kVK_Space, autorepeat: true)))
        #expect(!manager.handleEvent(KeyEvents.keyDown(kVK_Space, controlShift, autorepeat: true)))
        #expect(!manager.handleEvent(KeyEvents.keyUp(kVK_Space)))
        #expect(await callbacks.settled() == [])
    }

    @Test func claimedPressWithRepeatsReportsExactlyOnePressAndRelease() async {
        let manager = HotkeyManager(store: ShortcutStore(defaults: store.defaults))
        let callbacks = HotkeyCallbacks(observing: manager)

        #expect(manager.handleEvent(KeyEvents.keyDown(kVK_Space, controlShift)))
        for _ in 0..<3 {
            #expect(manager.handleEvent(KeyEvents.keyDown(kVK_Space, controlShift, autorepeat: true)))
        }
        #expect(manager.handleEvent(KeyEvents.keyUp(kVK_Space, controlShift)))
        #expect(await callbacks.settled() == [.down, .up])
    }

    @Test func unclaimedPressOfTheKeyForgetsTheHeldState() async {
        let manager = HotkeyManager(store: ShortcutStore(defaults: store.defaults))
        let callbacks = HotkeyCallbacks(observing: manager)

        _ = manager.handleEvent(KeyEvents.keyDown(kVK_Space, controlShift))
        #expect(!manager.handleEvent(KeyEvents.keyDown(kVK_Space)))
        #expect(!manager.handleEvent(KeyEvents.keyUp(kVK_Space)))
        #expect(await callbacks.settled() == [.down])
    }

    @Test func shortcutWithoutModifiersLetsCommandF5Through() {
        let manager = HotkeyManager(store: ShortcutStore(defaults: store.defaults))
        manager.setHotkey(keyCode: UInt16(kVK_F5), modifiers: [])
        #expect(!manager.handleEvent(KeyEvents.keyDown(kVK_F5, .maskCommand)))
        #expect(!manager.handleEvent(KeyEvents.keyUp(kVK_F5, .maskCommand)))
    }

    @Test func shortcutWithoutModifiersMatchesFnF5() {
        let manager = HotkeyManager(store: ShortcutStore(defaults: store.defaults))
        manager.setHotkey(keyCode: UInt16(kVK_F5), modifiers: [])
        #expect(manager.handleEvent(KeyEvents.keyDown(kVK_F5, .maskSecondaryFn)))
        #expect(manager.handleEvent(KeyEvents.keyUp(kVK_F5, .maskSecondaryFn)))
    }

    // MARK: Shortcut capture

    @Test func captureLetsEveryEventThroughAndCancelsAHeldHotkey() async {
        let manager = HotkeyManager(store: ShortcutStore(defaults: store.defaults))
        let callbacks = HotkeyCallbacks(observing: manager)

        _ = manager.handleEvent(KeyEvents.keyDown(kVK_Space, controlShift))
        manager.beginShortcutCapture()
        #expect(!manager.handleEvent(KeyEvents.keyUp(kVK_Space, controlShift)))
        #expect(!manager.handleEvent(KeyEvents.keyDown(kVK_Space, controlShift)))
        #expect(await callbacks.settled() == [.down, .cancel])
    }

    @Test func hotkeyWorksAgainAfterCapture() async {
        let manager = HotkeyManager(store: ShortcutStore(defaults: store.defaults))
        let callbacks = HotkeyCallbacks(observing: manager)

        manager.beginShortcutCapture()
        manager.endShortcutCapture()
        #expect(manager.handleEvent(KeyEvents.keyDown(kVK_Space, controlShift)))
        #expect(await callbacks.settled() == [.down])
    }

    // MARK: Callback delivery

    @Test func callbacksRunOnTheMainQueueAfterTheConsumeDecision() async {
        let manager = HotkeyManager(store: ShortcutStore(defaults: store.defaults))
        let callbacks = HotkeyCallbacks(observing: manager)

        #expect(manager.handleEvent(KeyEvents.keyDown(kVK_Space, controlShift)))
        manager.beginShortcutCapture()
        #expect(callbacks.received.isEmpty)
        #expect(await callbacks.settled() == [.down, .cancel])
    }

    @Test func callbacksQueuedBeforeTheManagerIsReleasedNeverRun() async {
        var manager: HotkeyManager? = HotkeyManager(store: ShortcutStore(defaults: store.defaults))
        let callbacks = HotkeyCallbacks(observing: manager!)

        _ = manager?.handleEvent(KeyEvents.keyDown(kVK_Space, controlShift))
        manager?.resetHeldState()
        manager = nil

        #expect(await callbacks.settled().isEmpty)
    }

    // MARK: Modifier-only shortcut events

    @Test func modifierChordIsReportedButNeverConsumed() async {
        let manager = modifierOnlyManager()
        let callbacks = HotkeyCallbacks(observing: manager)

        #expect(!manager.handleEvent(KeyEvents.flagsChanged(kVK_Control, .maskControl)))
        #expect(await callbacks.settled() == [])
        #expect(!manager.handleEvent(KeyEvents.flagsChanged(kVK_Shift, controlShift)))
        #expect(await callbacks.settled() == [.down])
        #expect(!manager.handleEvent(KeyEvents.flagsChanged(kVK_Shift, .maskControl)))
        #expect(await callbacks.settled() == [.down, .up])
    }

    @Test func extraModifierCancelsAndBlocksUntilEverythingIsReleased() async {
        let manager = modifierOnlyManager()
        let callbacks = HotkeyCallbacks(observing: manager)

        _ = manager.handleEvent(KeyEvents.flagsChanged(kVK_Shift, controlShift))
        _ = manager.handleEvent(KeyEvents.flagsChanged(kVK_Command, [.maskControl, .maskShift, .maskCommand]))
        _ = manager.handleEvent(KeyEvents.flagsChanged(kVK_Command, controlShift))
        #expect(await callbacks.settled() == [.down, .cancel])

        _ = manager.handleEvent(KeyEvents.flagsChanged(kVK_Shift, []))
        _ = manager.handleEvent(KeyEvents.flagsChanged(kVK_Shift, controlShift))
        #expect(await callbacks.settled() == [.down, .cancel, .down])
    }

    @Test func keyPressedWhileTheChordIsHeldCancels() async {
        let manager = modifierOnlyManager()
        let callbacks = HotkeyCallbacks(observing: manager)

        _ = manager.handleEvent(KeyEvents.flagsChanged(kVK_Shift, controlShift))
        #expect(!manager.handleEvent(KeyEvents.keyDown(kVK_ANSI_A, controlShift)))
        _ = manager.handleEvent(KeyEvents.flagsChanged(kVK_Shift, .maskControl))
        #expect(await callbacks.settled() == [.down, .cancel])
    }

    @Test func chordReachedAfterAnotherShortcutDoesNotFire() async {
        let manager = modifierOnlyManager()
        let callbacks = HotkeyCallbacks(observing: manager)

        _ = manager.handleEvent(KeyEvents.flagsChanged(kVK_Control, .maskControl))
        _ = manager.handleEvent(KeyEvents.keyDown(kVK_ANSI_C, .maskControl))
        _ = manager.handleEvent(KeyEvents.flagsChanged(kVK_Shift, controlShift))
        #expect(await callbacks.settled() == [])

        _ = manager.handleEvent(KeyEvents.flagsChanged(kVK_Control, []))
        _ = manager.handleEvent(KeyEvents.flagsChanged(kVK_Shift, controlShift))
        #expect(await callbacks.settled() == [.down])
    }

    @Test func heldFnKeyCountsAsAnExtraModifier() async {
        let manager = modifierOnlyManager()
        let callbacks = HotkeyCallbacks(observing: manager)

        _ = manager.handleEvent(KeyEvents.flagsChanged(kVK_Function, .maskSecondaryFn))
        _ = manager.handleEvent(KeyEvents.flagsChanged(kVK_Shift, [.maskControl, .maskShift, .maskSecondaryFn]))
        #expect(await callbacks.settled() == [])
    }

    @Test func fnFlagWithoutTheFnKeyDoesNotCount() async {
        let manager = modifierOnlyManager()
        let callbacks = HotkeyCallbacks(observing: manager)

        _ = manager.handleEvent(KeyEvents.flagsChanged(kVK_Shift, [.maskControl, .maskShift, .maskSecondaryFn]))
        #expect(await callbacks.settled() == [.down])
    }

    @Test func captureEndedWhileChordModifiersAreUpAllowsTheChord() async {
        let manager = modifierOnlyManager()
        let callbacks = HotkeyCallbacks(observing: manager)

        manager.beginShortcutCapture()
        #expect(!manager.handleEvent(KeyEvents.flagsChanged(kVK_Shift, controlShift)))
        #expect(await callbacks.settled() == [])
        manager.endShortcutCapture()
        _ = manager.handleEvent(KeyEvents.flagsChanged(kVK_Shift, []))
        _ = manager.handleEvent(KeyEvents.flagsChanged(kVK_Shift, controlShift))
        #expect(await callbacks.settled() == [.down])
    }

    // MARK: Globe key

    @Test func globeKeyPressAndReleaseAreConsumed() async {
        let manager = globeManager()
        let callbacks = HotkeyCallbacks(observing: manager)

        #expect(manager.handleEvent(KeyEvents.flagsChanged(kVK_Function, .maskSecondaryFn)))
        #expect(manager.handleEvent(KeyEvents.flagsChanged(kVK_Function, [])))
        #expect(await callbacks.settled() == [.down, .up])
    }

    @Test func fnFlagFromAnotherModifierStillTriggersTheGlobeShortcut() async {
        let manager = globeManager()
        let callbacks = HotkeyCallbacks(observing: manager)

        #expect(manager.handleEvent(KeyEvents.flagsChanged(kVK_Shift, [.maskShift, .maskSecondaryFn])))
        #expect(await callbacks.settled() == [.down])
    }

    // MARK: Helpers

    private func modifierOnlyManager() -> HotkeyManager {
        let manager = HotkeyManager(store: ShortcutStore(defaults: store.defaults))
        manager.setHotkey(keyCode: nil, modifiers: controlShift)
        return manager
    }

    /// Loaded from defaults so that no system Fn key monitor is installed.
    private func globeManager() -> HotkeyManager {
        store.defaults.set(kVK_Function, forKey: "hotkeyKeyCode")
        store.defaults.set(UInt64(0), forKey: "hotkeyModifiers")
        let manager = HotkeyManager(store: ShortcutStore(defaults: store.defaults))
        manager.loadSavedHotkey()
        return manager
    }
}
