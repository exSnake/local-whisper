import Testing
@testable import Sottovoce

struct VocabularyTests {
    @Test(arguments: ["", " ", "\t ", "  \t"])
    func blankDraftGivesNoTerm(_ draft: String) {
        #expect(Vocabulary.term(from: draft) == nil)
    }

    @Test func draftIsTrimmedOfSpacesAndTabsOnly() {
        #expect(Vocabulary.term(from: "  Sottovoce\t") == "Sottovoce")
        #expect(Vocabulary.term(from: "\nSottovoce\n") == "\nSottovoce\n")
        #expect(Vocabulary.term(from: " Whisper Kit ") == "Whisper Kit")
    }

    @Test func addingAppendsInOrder() throws {
        let vocabulary = try #require(Vocabulary().adding("Sottovoce")?.adding("Kubernetes"))
        #expect(vocabulary.terms == ["Sottovoce", "Kubernetes"])
    }

    @Test func exactDuplicateIsRefused() {
        let vocabulary = Vocabulary(terms: ["Sottovoce"])
        #expect(vocabulary.adding("Sottovoce") == nil)
    }

    @Test func termsDifferingOnlyInCaseAreDistinct() {
        let vocabulary = Vocabulary(terms: ["Sottovoce"])
        #expect(vocabulary.adding("sottovoce")?.terms == ["Sottovoce", "sottovoce"])
    }

    @Test func removingKeepsTheOrderOfTheRest() {
        let vocabulary = Vocabulary(terms: ["a", "b", "c"])
        #expect(vocabulary.removing(at: 1).terms == ["a", "c"])
        #expect(vocabulary.removing(at: 0).terms == ["b", "c"])
        #expect(vocabulary.removing(at: 2).terms == ["a", "b"])
    }

    @Test func promptIsNilWhenEmpty() {
        #expect(Vocabulary().prompt == nil)
    }

    @Test func promptJoinsTermsWithACommaAndASpace() {
        #expect(Vocabulary(terms: ["Sottovoce"]).prompt == "Sottovoce")
        #expect(Vocabulary(terms: ["Sottovoce", "WhisperKit", "Kubernetes"]).prompt == "Sottovoce, WhisperKit, Kubernetes")
    }
}
