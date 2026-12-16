import Combine

/// What the app needs from an updater: a check on demand, whether one can start, and the
/// automatic checks setting. `SparkleUpdater` implements it in a bundled app with a feed.
@MainActor
protocol SoftwareUpdater: AnyObject {
    /// Whether a check can start now, published at subscription and on every change. It is false
    /// while a check or an update is in progress.
    var canCheckForUpdates: AnyPublisher<Bool, Never> { get }
    /// Whether the updater checks the feed on its own schedule. The updater stores the value.
    var automaticallyChecksForUpdates: Bool { get set }
    /// Checks the feed now and shows what it finds.
    func checkForUpdates()
}
