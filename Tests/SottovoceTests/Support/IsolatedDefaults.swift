import Foundation

/// A `UserDefaults` suite named by an absolute path inside a temporary directory, so its
/// plist lives there and tests never read or write the app's real defaults domains.
/// The directory is deleted when the instance goes away.
final class IsolatedDefaults {
    let name: String
    let defaults: UserDefaults
    private let directory = TemporaryDirectory()

    init() {
        name = directory.url.appendingPathComponent("defaults").path
        defaults = UserDefaults(suiteName: name)!
    }

    deinit {
        // Flushes pending writes so the preferences daemon does not recreate the directory later.
        defaults.synchronize()
    }
}
