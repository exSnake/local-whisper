import Combine
import Foundation
import Sparkle

/// Sparkle's standard updater, with its own windows for the found update, the download and the
/// install. It reads the feed URL and the public key from the bundle's Info.plist.
@MainActor
final class SparkleUpdater: SoftwareUpdater {
    private let controller: SPUStandardUpdaterController

    /// Starts Sparkle for `bundle`, or returns nil when the bundle has no `UpdateFeed`, as under
    /// `swift run`.
    init?(bundle: Bundle) {
        guard UpdateFeed(info: bundle.infoDictionary ?? [:], bundleURL: bundle.bundleURL) != nil else { return nil }
        controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
    }

    var canCheckForUpdates: AnyPublisher<Bool, Never> {
        controller.updater.publisher(for: \.canCheckForUpdates, options: [.initial, .new])
            .receive(on: DispatchQueue.main)
            .eraseToAnyPublisher()
    }

    var automaticallyChecksForUpdates: Bool {
        get { controller.updater.automaticallyChecksForUpdates }
        set { controller.updater.automaticallyChecksForUpdates = newValue }
    }

    func checkForUpdates() {
        controller.checkForUpdates(nil)
    }
}
