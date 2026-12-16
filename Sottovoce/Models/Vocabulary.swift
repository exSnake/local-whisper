import Foundation

/// The words and phrases the user wants transcriptions to favour, in the order they were added.
struct Vocabulary: Equatable {
    private(set) var terms: [String]

    init(terms: [String] = []) {
        self.terms = terms
    }

    /// `draft` without leading and trailing spaces or tabs, or nil when nothing else is left.
    static func term(from draft: String) -> String? {
        let trimmed = draft.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? nil : trimmed
    }

    /// The terms joined by a comma and a space, or nil when there are none.
    var prompt: String? {
        terms.isEmpty ? nil : terms.joined(separator: ", ")
    }

    /// This vocabulary with `term` appended, or nil when it already holds exactly that term.
    func adding(_ term: String) -> Vocabulary? {
        terms.contains(term) ? nil : Vocabulary(terms: terms + [term])
    }

    /// This vocabulary without the term at `index`.
    func removing(at index: Int) -> Vocabulary {
        var terms = terms
        terms.remove(at: index)
        return Vocabulary(terms: terms)
    }
}
