import Testing
@testable import Sottovoce

@MainActor
struct UpdateControllerTests {
    @Test func withoutAnUpdaterThereAreNoControls() {
        let controller = UpdateController(updater: nil)

        #expect(controller.controls == nil)
    }

    @Test func withoutAnUpdaterCheckingAndTogglingDoNothing() {
        let controller = UpdateController(updater: nil)

        controller.checkNow()
        controller.checksAutomatically = true

        #expect(!controller.checksAutomatically)
    }

    @Test func controlsFollowTheUpdatersSettings() {
        let updater = FakeSoftwareUpdater(canCheckForUpdates: true, automaticallyChecksForUpdates: false)
        let controller = UpdateController(updater: updater)

        #expect(controller.controls == UpdateControls(canCheck: true, checksAutomatically: false))
    }

    @Test func aCheckInProgressDisablesTheCheckUntilItEnds() {
        let updater = FakeSoftwareUpdater()
        let controller = UpdateController(updater: updater)

        updater.setCanCheck(false)
        #expect(controller.controls?.canCheck == false)

        updater.setCanCheck(true)
        #expect(controller.controls?.canCheck == true)
    }

    @Test func checkNowAsksTheUpdater() {
        let updater = FakeSoftwareUpdater()
        let controller = UpdateController(updater: updater)

        controller.checkNow()

        #expect(updater.checks == 1)
    }

    @Test func checkNowIsIgnoredWhileACheckRuns() {
        let updater = FakeSoftwareUpdater(canCheckForUpdates: false)
        let controller = UpdateController(updater: updater)

        controller.checkNow()

        #expect(updater.checks == 0)
    }

    @Test func togglingAutomaticChecksWritesTheUpdaterAndNotifiesObservers() {
        let updater = FakeSoftwareUpdater(automaticallyChecksForUpdates: true)
        let controller = UpdateController(updater: updater)
        var notifications = 0
        let subscription = controller.objectWillChange.sink { notifications += 1 }

        controller.checksAutomatically = false

        #expect(!updater.automaticallyChecksForUpdates)
        #expect(controller.controls?.checksAutomatically == false)
        #expect(notifications == 1)
        subscription.cancel()
    }
}
