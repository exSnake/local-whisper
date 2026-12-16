import Combine

/// Gives the popover and the About pane the updater, when the app has one.
@MainActor
final class UpdateController: ObservableObject {
    private let updater: (any SoftwareUpdater)?
    @Published private var canCheck = false
    private var subscription: AnyCancellable?

    /// `updater` is nil when the app runs without one, as under `swift run` and in tests.
    init(updater: (any SoftwareUpdater)?) {
        self.updater = updater
        subscription = updater?.canCheckForUpdates.sink { [weak self] in self?.canCheck = $0 }
    }

    /// What the update controls show, or nil without an updater.
    var controls: UpdateControls? {
        guard let updater else { return nil }
        return UpdateControls(canCheck: canCheck, checksAutomatically: updater.automaticallyChecksForUpdates)
    }

    /// Whether the updater checks on its own schedule; false and unchangeable without an updater.
    var checksAutomatically: Bool {
        get { updater?.automaticallyChecksForUpdates ?? false }
        set {
            guard let updater else { return }
            objectWillChange.send()
            updater.automaticallyChecksForUpdates = newValue
        }
    }

    /// Checks for updates now, unless a check is already running or there is no updater.
    func checkNow() {
        guard canCheck else { return }
        updater?.checkForUpdates()
    }
}
