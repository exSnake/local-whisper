@testable import Sottovoce

extension ModelOption {
    /// The catalog entry with `id`, which a test knows is offered.
    static func option(_ id: String) -> ModelOption {
        all.first { $0.id == id }!
    }
}
