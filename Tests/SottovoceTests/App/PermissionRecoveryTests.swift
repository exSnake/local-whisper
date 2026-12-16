import AVFoundation
import Testing
@testable import Sottovoce

@MainActor
final class PermissionRecoveryTests {
    private let recorder = EventRecorder()
    private var microphone: AVAuthorizationStatus = .denied
    private var trusted = false
    private var modelMissing = true
    private var shortcutActive = false
    private var shortcutStarts = true

    private lazy var permissions = PermissionsService(
        microphoneStatus: { [unowned self] in microphone },
        requestMicrophoneAccess: { false },
        isAccessibilityTrusted: { [unowned self] in trusted }
    )

    private lazy var recovery = PermissionRecovery(
        permissions: permissions,
        isModelMissing: { [unowned self] in modelMissing },
        loadModel: { [recorder] in recorder.record("load model") },
        isShortcutActive: { [unowned self] in shortcutActive },
        startShortcut: { [unowned self] in
            recorder.record("start shortcut")
            shortcutActive = shortcutStarts
            return shortcutStarts
        }
    )

    /// Runs the launch check with the current fakes, then begins the recovery.
    private func launch() async {
        await permissions.checkAllPermissions()
        recovery.begin()
    }

    // MARK: Microphone

    @Test func grantingTheMicrophoneLoadsTheModelThatLaunchSkipped() async {
        await launch()

        microphone = .authorized
        permissions.recheck()

        #expect(recorder.events == ["load model"])
    }

    @Test func theModelLoadsOncePerGrant() async {
        await launch()
        microphone = .authorized

        permissions.recheck()
        permissions.recheck()
        await permissions.checkAllPermissions()

        #expect(recorder.events == ["load model"])
    }

    @Test func aGrantWhileAModelIsLoadedOrLoadingLoadsNothing() async {
        await launch()
        modelMissing = false

        microphone = .authorized
        permissions.recheck()

        #expect(recorder.events.isEmpty)
    }

    @Test func aMicrophoneGrantedAtLaunchLeavesTheLoadToLaunch() async {
        microphone = .authorized
        await launch()

        permissions.recheck()

        #expect(recorder.events.isEmpty)
    }

    @Test func aMicrophoneGrantedAgainAfterARevocationLoadsAgain() async {
        await launch()
        microphone = .authorized
        permissions.recheck()
        microphone = .denied
        permissions.recheck()

        microphone = .authorized
        permissions.recheck()

        #expect(recorder.events == ["load model", "load model"])
    }

    // MARK: Accessibility

    @Test func accessibilityGrantedAtLaunchStartsTheShortcut() async {
        trusted = true
        await launch()

        #expect(recorder.events == ["start shortcut"])
        #expect(!recovery.needsRelaunch)
    }

    @Test func withoutAccessibilityAtLaunchTheShortcutIsNotTried() async {
        await launch()

        #expect(recorder.events.isEmpty)
        #expect(!recovery.needsRelaunch)
    }

    @Test func grantingAccessibilityStartsTheShortcutOnce() async {
        await launch()

        trusted = true
        permissions.recheck()
        permissions.recheck()

        #expect(recorder.events == ["start shortcut"])
        #expect(!recovery.needsRelaunch)
    }

    @Test func aShortcutThatStillFailsAfterTheGrantAsksForARelaunch() async {
        shortcutStarts = false
        await launch()

        trusted = true
        permissions.recheck()

        #expect(recorder.events == ["start shortcut"])
        #expect(recovery.needsRelaunch)
    }

    @Test func aShortcutThatFailsAtLaunchWithAccessibilityAsksForARelaunch() async {
        trusted = true
        shortcutStarts = false
        await launch()

        #expect(recovery.needsRelaunch)
    }

    @Test func aRunningShortcutIsNotStartedAgain() async {
        await launch()
        shortcutActive = true

        trusted = true
        permissions.recheck()

        #expect(recorder.events.isEmpty)
        #expect(!recovery.needsRelaunch)
    }

    @Test func revokingAccessibilityDropsTheRelaunchNote() async {
        trusted = true
        shortcutStarts = false
        await launch()

        trusted = false
        permissions.recheck()

        #expect(!recovery.needsRelaunch)
    }
}
