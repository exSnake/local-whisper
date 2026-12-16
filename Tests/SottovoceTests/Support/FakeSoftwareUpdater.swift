import Combine
@testable import Sottovoce

/// Holds the updater's settings in memory and counts the checks asked of it.
@MainActor
final class FakeSoftwareUpdater: SoftwareUpdater {
    private let canCheck: CurrentValueSubject<Bool, Never>
    private(set) var checks = 0
    var automaticallyChecksForUpdates: Bool

    init(canCheckForUpdates: Bool = true, automaticallyChecksForUpdates: Bool = true) {
        canCheck = CurrentValueSubject(canCheckForUpdates)
        self.automaticallyChecksForUpdates = automaticallyChecksForUpdates
    }

    var canCheckForUpdates: AnyPublisher<Bool, Never> {
        canCheck.eraseToAnyPublisher()
    }

    /// Makes a check possible or impossible, as Sparkle does when a check starts or ends.
    func setCanCheck(_ value: Bool) {
        canCheck.send(value)
    }

    func checkForUpdates() {
        checks += 1
    }
}
