import Carbon.HIToolbox
import Combine
import CoreGraphics
import Testing
@testable import Sottovoce

@MainActor
struct ShortcutControllerTests {
    private let store = IsolatedDefaults()
    private let optionSpace = Shortcut(keyCode: UInt16(kVK_Space), modifiers: [.maskAlternate])
    private let optionCommand = Shortcut(keyCode: nil, modifiers: [.maskAlternate, .maskCommand])

    private func makeController() -> ShortcutController {
        ShortcutController(
            hotkeys: HotkeyManager(store: ShortcutStore(defaults: store.defaults)),
            formatter: ShortcutFormatter(keyName: { _ in nil })
        )
    }

    @Test func startsWithTheManagersShortcut() {
        let controller = makeController()
        #expect(controller.shortcut == .default)
        #expect(controller.keycaps == [.label("⌃"), .label("⇧"), .label("Space")])
    }

    @Test func applyingAValidShortcutMakesItCurrentAndSavesIt() {
        let controller = makeController()
        controller.apply(optionSpace)
        #expect(controller.shortcut == optionSpace)
        #expect(controller.keycaps == [.label("⌥"), .label("Space")])
        #expect(ShortcutStore(defaults: store.defaults).load(over: .default) == optionSpace)
    }

    @Test func applyingAModifierOnlyShortcutSavesItWithoutAKey() {
        let controller = makeController()
        controller.apply(optionCommand)
        #expect(controller.shortcut == optionCommand)
        #expect(controller.keycaps == [.label("⌥"), .label("⌘")])
        #expect(ShortcutStore(defaults: store.defaults).load(over: .default) == optionCommand)
    }

    @Test func aSingleModifierIsRejectedAndTheCurrentShortcutStays() {
        let controller = makeController()
        controller.apply(optionSpace)
        controller.apply(Shortcut(keyCode: nil, modifiers: [.maskCommand]))
        #expect(controller.shortcut == optionSpace)
        #expect(ShortcutStore(defaults: store.defaults).load(over: .default) == optionSpace)
    }

    @Test func onlyTheAppliedPresetIsCurrent() {
        let controller = makeController()
        let fnF5 = Shortcut(keyCode: UInt16(kVK_F5), modifiers: [])
        controller.apply(fnF5)
        #expect(controller.isCurrent(fnF5))
        #expect(!controller.isCurrent(optionSpace))
        #expect(!controller.isCurrent(Shortcut(keyCode: UInt16(kVK_F5), modifiers: [.maskControl])))
        #expect(!controller.isCurrent(.default))
    }

    @Test func applyingNotifiesObservers() {
        let controller = makeController()
        var notifications = 0
        let subscription = controller.objectWillChange.sink { notifications += 1 }
        controller.apply(optionSpace)
        #expect(notifications == 1)
        subscription.cancel()
    }
}
