import Foundation

/// A `UserDefaults` suite with a unique name, removed when the instance goes away,
/// so tests never read or write the app's real defaults domains.
final class IsolatedDefaults {
    let name: String
    let defaults: UserDefaults

    init() {
        name = "sottovoce-tests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: name)!
    }

    deinit {
        defaults.removePersistentDomain(forName: name)
    }
}
