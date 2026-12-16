import AppKit
import Carbon.HIToolbox
import CoreGraphics
import Testing
@testable import Sottovoce

/// How `HotkeyManager` starts and stops the event tap and the Fn/Globe key monitors, and how the
/// tap callback answers the system, all against `FakeInputSystem`.
@MainActor
struct HotkeyManagerSystemTests {
    private let store = IsolatedDefaults()
    private let system = FakeInputSystem()
    private let controlShift: CGEventFlags = [.maskControl, .maskShift]

    // MARK: Start

    @Test func withoutAccessibilityTrustNoTapIsCreated() {
        system.trusted = false
        let manager = globeManager()

        #expect(!manager.start())

        #expect(!manager.isMonitoring)
        #expect(system.requestedLocations.isEmpty)
        #expect(system.enables.isEmpty)
        #expect(system.liveMonitors.isEmpty)
    }

    @Test func aStartRefusedWithoutTrustSucceedsOnceTrustIsGranted() {
        system.trusted = false
        let manager = system.manager(store: ShortcutStore(defaults: store.defaults))
        manager.start()

        system.trusted = true

        #expect(manager.start())
        #expect(manager.isMonitoring)
        #expect(system.requestedLocations == [.cghidEventTap])
        manager.stop()
    }

    @Test func hidTapWatchesKeysAndModifiersAndStartsTheFnMonitors() {
        let manager = globeManager()

        #expect(manager.start())

        #expect(manager.isMonitoring)
        #expect(system.requestedLocations == [.cghidEventTap])
        let keys: CGEventMask = (1 << CGEventType.keyDown.rawValue) | (1 << CGEventType.keyUp.rawValue)
        #expect(system.requestedMask == keys | (1 << CGEventType.flagsChanged.rawValue))
        #expect(system.enables == [true])
        #expect(system.tapIsOnMainRunLoop)
        #expect(system.globalMonitors.count == 1)
        #expect(system.localMonitors.count == 1)
        manager.stop()
    }

    @Test func hidTapLeavesTheFnMonitorsOffForAShortcutWithoutGlobe() {
        let manager = system.manager(store: ShortcutStore(defaults: store.defaults))

        manager.start()

        #expect(system.requestedLocations == [.cghidEventTap])
        #expect(system.liveMonitors.isEmpty)
        manager.stop()
    }

    @Test func hidFailureFallsBackToASessionTapWithoutTheFnMonitors() {
        system.failingLocations = [.cghidEventTap]
        let manager = globeManager()

        manager.start()

        #expect(system.requestedLocations == [.cghidEventTap, .cgSessionEventTap])
        #expect(system.enables == [true])
        #expect(system.tapIsOnMainRunLoop)
        #expect(system.liveMonitors.isEmpty)
        manager.stop()
    }

    @Test func noTapIsEnabledWhenBothLocationsFail() {
        system.failingLocations = [.cghidEventTap, .cgSessionEventTap]
        let manager = globeManager()

        #expect(!manager.start())
        #expect(!manager.isMonitoring)

        #expect(system.requestedLocations == [.cghidEventTap, .cgSessionEventTap])
        #expect(system.enables.isEmpty)
        #expect(system.liveMonitors.isEmpty)
    }

    @Test func startingTwiceCreatesOneTap() {
        let manager = system.manager(store: ShortcutStore(defaults: store.defaults))

        manager.start()
        #expect(manager.start())

        #expect(system.requestedLocations == [.cghidEventTap])
        manager.stop()
    }

    // MARK: Tap callback

    @Test func consumedEventIsSwallowedAndOthersPassUnchanged() async {
        let manager = system.manager(store: ShortcutStore(defaults: store.defaults))
        let callbacks = HotkeyCallbacks(observing: manager)
        manager.start()

        let other = KeyEvents.keyDown(kVK_ANSI_A, controlShift)
        #expect(system.deliver(.keyDown, other) === other)
        #expect(system.deliver(.keyDown, KeyEvents.keyDown(kVK_Space, controlShift)) == nil)
        #expect(system.deliver(.keyUp, KeyEvents.keyUp(kVK_Space, controlShift)) == nil)
        #expect(await callbacks.settled() == [.down, .up])
        manager.stop()
    }

    @Test func syntheticEventPassesWithoutReachingTheShortcut() async {
        let manager = system.manager(store: ShortcutStore(defaults: store.defaults))
        let callbacks = HotkeyCallbacks(observing: manager)
        manager.start()

        let typed = KeyEvents.keyDown(kVK_Space, controlShift)
        typed.setIntegerValueField(.eventSourceUserData, value: KeyEventPoster.syntheticEventTag)

        #expect(system.deliver(.keyDown, typed) === typed)
        #expect(await callbacks.settled().isEmpty)
        manager.stop()
    }

    @Test func ourPasteAndTypingWhileCommandOptionIsHeldNeitherCancelNorEndTheChord() async {
        let commandOption: CGEventFlags = [.maskCommand, .maskAlternate]
        ShortcutStore(defaults: store.defaults).save(Shortcut(keyCode: nil, modifiers: commandOption))
        let manager = system.manager(store: ShortcutStore(defaults: store.defaults))
        manager.loadSavedHotkey()
        let callbacks = HotkeyCallbacks(observing: manager)
        manager.start()

        _ = system.deliver(.flagsChanged, KeyEvents.flagsChanged(kVK_Command, .maskCommand))
        _ = system.deliver(.flagsChanged, KeyEvents.flagsChanged(kVK_Option, commandOption))
        let synthetic = [
            KeyEvents.keyDown(kVK_ANSI_V, .maskCommand), KeyEvents.keyUp(kVK_ANSI_V, .maskCommand),
            KeyEvents.keyDown(kVK_ANSI_A), KeyEvents.keyUp(kVK_ANSI_A),
        ]
        for event in synthetic {
            event.setIntegerValueField(.eventSourceUserData, value: KeyEventPoster.syntheticEventTag)
            #expect(system.deliver(event.type, event) === event)
        }
        _ = system.deliver(.flagsChanged, KeyEvents.flagsChanged(kVK_Option, .maskCommand))

        #expect(await callbacks.settled() == [.down, .up])
        manager.stop()
    }

    @Test(arguments: [CGEventType.tapDisabledByTimeout, .tapDisabledByUserInput])
    func disabledTapIsEnabledAgainAndAHeldHotkeyReleased(_ disabled: CGEventType) async {
        let manager = system.manager(store: ShortcutStore(defaults: store.defaults))
        let callbacks = HotkeyCallbacks(observing: manager)
        manager.start()
        _ = system.deliver(.keyDown, KeyEvents.keyDown(kVK_Space, controlShift))

        let notice = KeyEvents.keyDown(kVK_Space, controlShift)
        #expect(system.deliver(disabled, notice) === notice)

        #expect(system.enables == [true, true])
        #expect(await callbacks.settled() == [.down, .up])
        manager.stop()
    }

    @Test func disabledTapWithNothingHeldReportsNothing() async {
        let manager = system.manager(store: ShortcutStore(defaults: store.defaults))
        let callbacks = HotkeyCallbacks(observing: manager)
        manager.start()

        _ = system.deliver(.tapDisabledByTimeout, KeyEvents.keyDown(kVK_Space))

        #expect(system.enables == [true, true])
        #expect(await callbacks.settled().isEmpty)
        manager.stop()
    }

    // MARK: Stop

    @Test func stopDisablesTheTapAndRemovesTheSourceAndBothMonitors() {
        let manager = globeManager()
        manager.start()

        manager.stop()

        #expect(!manager.isMonitoring)
        #expect(system.enables == [true, false])
        #expect(!system.tapIsOnMainRunLoop)
        #expect(Set(system.removedMonitors) == Set(system.globalMonitors.keys).union(system.localMonitors.keys))
        #expect(system.liveMonitors.isEmpty)
    }

    @Test func stopForgetsAHeldHotkeyWithoutReportingIt() async {
        let manager = system.manager(store: ShortcutStore(defaults: store.defaults))
        let callbacks = HotkeyCallbacks(observing: manager)
        manager.start()
        _ = system.deliver(.keyDown, KeyEvents.keyDown(kVK_Space, controlShift))

        manager.stop()

        #expect(await callbacks.settled() == [.down])
        #expect(!manager.handleEvent(KeyEvents.keyUp(kVK_Space, controlShift)))
    }

    @Test func startAfterStopCreatesANewTap() {
        let manager = system.manager(store: ShortcutStore(defaults: store.defaults))
        manager.start()
        manager.stop()

        manager.start()

        #expect(system.requestedLocations == [.cghidEventTap, .cghidEventTap])
        #expect(system.tapIsOnMainRunLoop)
        manager.stop()
    }

    // MARK: Fn monitors

    @Test func fnMonitorsReportTheGlobeKeyAndLetTheEventThrough() async throws {
        let manager = globeManager()
        let callbacks = HotkeyCallbacks(observing: manager)
        manager.start()

        let pressed = try #require(NSEvent(cgEvent: KeyEvents.flagsChanged(kVK_Function, .maskSecondaryFn)))
        let released = try #require(NSEvent(cgEvent: KeyEvents.flagsChanged(kVK_Function, [])))
        let global = try #require(system.globalMonitors.values.first)
        let local = try #require(system.localMonitors.values.first)
        global(pressed)
        let passed = local(released)

        #expect(passed === released)
        #expect(await callbacks.settled() == [.down, .up])
        manager.stop()
    }

    @Test func switchingToGlobeStartsTheFnMonitorsAndSwitchingAwayRemovesThem() {
        let manager = system.manager(store: ShortcutStore(defaults: store.defaults))
        manager.start()

        manager.setHotkey(keyCode: UInt16(kVK_Function), modifiers: [])
        #expect(system.liveMonitors.count == 2)

        manager.setHotkey(keyCode: 179, modifiers: [])
        #expect(system.globalMonitors.count == 1)
        #expect(system.localMonitors.count == 1)
        #expect(system.removedMonitors.isEmpty)

        manager.setHotkey(keyCode: UInt16(kVK_Space), modifiers: controlShift)
        #expect(system.liveMonitors.isEmpty)
        #expect(system.removedMonitors.count == 2)

        manager.setHotkey(keyCode: UInt16(kVK_F5), modifiers: [])
        #expect(system.globalMonitors.count == 1)
        #expect(system.removedMonitors.count == 2)
        manager.stop()
    }

    @Test func globeChosenBeforeTheTapStartsLeavesOnePairThatSwitchingAwayRemoves() async throws {
        system.trusted = false
        let manager = system.manager(store: ShortcutStore(defaults: store.defaults))
        let callbacks = HotkeyCallbacks(observing: manager)
        manager.start()
        manager.setHotkey(keyCode: UInt16(kVK_Function), modifiers: [])
        #expect(system.liveMonitors.isEmpty)

        system.trusted = true
        manager.start()
        #expect(system.liveMonitors.count == 2)

        manager.setHotkey(keyCode: UInt16(kVK_Space), modifiers: controlShift)
        #expect(system.liveMonitors.isEmpty)
        let pressed = try #require(NSEvent(cgEvent: KeyEvents.flagsChanged(kVK_Function, .maskSecondaryFn)))
        for (token, monitor) in system.localMonitors where system.liveMonitors.contains(token) {
            _ = monitor(pressed)
        }
        #expect(await callbacks.settled() == [])
        manager.stop()
    }

    @Test func startingTheFnMonitorAgainReplacesItsPair() {
        let monitor = system.fnMonitor()

        monitor.start { _ in }
        monitor.start { _ in }
        #expect(system.liveMonitors.count == 2)

        monitor.stop()
        #expect(system.liveMonitors.isEmpty)
    }

    @Test func switchingToGlobeForgetsAnFnPressSeenBefore() async throws {
        let manager = globeManager()
        let callbacks = HotkeyCallbacks(observing: manager)
        manager.start()
        let pressed = try #require(NSEvent(cgEvent: KeyEvents.flagsChanged(kVK_Function, .maskSecondaryFn)))
        let global = try #require(system.globalMonitors.values.first)
        global(pressed)
        #expect(await callbacks.settled() == [.down])

        manager.setHotkey(keyCode: UInt16(kVK_F5), modifiers: [])
        manager.setHotkey(keyCode: UInt16(kVK_Function), modifiers: [])
        let released = try #require(NSEvent(cgEvent: KeyEvents.flagsChanged(kVK_Function, [])))
        let token = try #require(system.globalMonitors.keys.max())
        let restarted = try #require(system.globalMonitors[token])
        restarted(released)

        #expect(await callbacks.settled() == [.down, .cancel])
        manager.stop()
    }

    // MARK: Helpers

    /// Loaded from defaults so that setting the shortcut starts no monitor.
    private func globeManager() -> HotkeyManager {
        store.defaults.set(kVK_Function, forKey: "hotkeyKeyCode")
        store.defaults.set(UInt64(0), forKey: "hotkeyModifiers")
        let manager = system.manager(store: ShortcutStore(defaults: store.defaults))
        manager.loadSavedHotkey()
        return manager
    }
}
