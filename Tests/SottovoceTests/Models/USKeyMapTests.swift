import Testing
@testable import Sottovoce

struct USKeyMapTests {
    @Test func whitespaceMapsToSpaceReturnAndTab() {
        #expect(USKeyMap.key(for: " ")! == (49, false))
        #expect(USKeyMap.key(for: "\n")! == (36, false))
        #expect(USKeyMap.key(for: "\t")! == (48, false))
    }

    @Test func capitalsAndShiftedSymbolsNeedShift() {
        #expect(USKeyMap.key(for: "q")! == (12, false))
        #expect(USKeyMap.key(for: "Q")! == (12, true))
        #expect(USKeyMap.key(for: "?")! == (44, true))
    }

    @Test(arguments: ["è", "€", "日", "\r"] as [Character])
    func charactersOutsideTheUSLayoutHaveNoKey(character: Character) {
        #expect(USKeyMap.key(for: character) == nil)
    }
}
