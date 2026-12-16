import Testing
@testable import Sottovoce

struct SettingsPaneTests {
    @Test func sidebarListsTheFivePanesInOrder() {
        #expect(SettingsPane.allCases.map(\.title) == ["Dictation", "Model", "Vocabulary", "Permissions", "About"])
    }

    @Test func arrowsMoveOnePaneAndStopAtTheEnds() {
        #expect(SettingsPane.dictation.previous == .dictation)
        #expect(SettingsPane.dictation.next == .model)
        #expect(SettingsPane.permissions.previous == .vocabulary)
        #expect(SettingsPane.about.next == .about)
    }
}
