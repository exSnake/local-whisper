import Carbon.HIToolbox
import Testing
@testable import Sottovoce

struct DictationPaneStateTests {
    private let formatter = ShortcutFormatter(keyName: { _ in nil })
    private let globe = Shortcut(keyCode: UInt16(kVK_Function), modifiers: [])
    private let optionCommand = Shortcut(keyCode: nil, modifiers: [.maskAlternate, .maskCommand])
    private let optionQ = Shortcut(keyCode: UInt16(kVK_ANSI_Q), modifiers: [.maskAlternate])

    private func state(_ shortcut: Shortcut, isCapturing: Bool = false) -> DictationPaneState {
        DictationPaneState(shortcut: shortcut, keycaps: formatter.keycaps(of: shortcut), isCapturing: isCapturing)
    }

    @Test func defaultShortcutMatchesItsPresetWithoutAFooter() {
        let pane = state(.default)
        #expect(pane.currentPreset?.title == "⌥⌘")
        #expect(pane.footer == .none)
    }

    @Test func theDefaultLeadsThePresetsAndControlShiftSpaceStaysOffered() {
        #expect(ShortcutPreset.all.first?.shortcut == .default)
        let controlShiftSpace = Shortcut(keyCode: UInt16(kVK_Space), modifiers: [.maskControl, .maskShift])
        #expect(ShortcutPreset.all.contains { $0.shortcut == controlShiftSpace && $0.title == "⌃⇧Space" })
    }

    @Test func globeShortcutShowsTheKeyboardNote() {
        let pane = state(globe)
        #expect(pane.keycaps == [.globe])
        #expect(pane.currentPreset?.title == "Globe key")
        #expect(pane.footer == .globeNote)
    }

    @Test func globeAsAModifierShowsTheKeyboardNote() {
        #expect(state(Shortcut(keyCode: UInt16(kVK_Space), modifiers: [.maskSecondaryFn])).footer == .globeNote)
    }

    @Test func modifierOnlyShortcutMatchesItsPreset() {
        let pane = state(optionCommand)
        #expect(pane.keycaps == [.label("⌥"), .label("⌘")])
        #expect(pane.currentPreset?.title == "⌥⌘")
    }

    @Test func customShortcutMatchesNoPreset() {
        #expect(state(optionQ).currentPreset == nil)
    }

    @Test func capturingShowsTheHintInPlaceOfTheGlobeNote() {
        #expect(state(globe, isCapturing: true).footer == .captureHint)
    }
}
