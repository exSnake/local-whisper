import AppKit
import AVFoundation
import Testing
@testable import Sottovoce

@MainActor
struct LaunchPermissionRequestTests {
    private let recorder = EventRecorder()

    private func makeActions(microphone: AVAuthorizationStatus = .notDetermined, trusted: Bool = false) -> (PermissionActions, PermissionsService) {
        let recorder = recorder
        let permissions = PermissionsService(
            microphoneStatus: { microphone },
            requestMicrophoneAccess: {
                recorder.record("microphone prompt answered")
                return true
            },
            isAccessibilityTrusted: { trusted }
        )
        let actions = PermissionActions(
            permissions: permissions,
            openURL: { _ in },
            promptForAccessibility: { recorder.record("accessibility prompt") }
        )
        return (actions, permissions)
    }

    @Test func missingAccessibilityIsAskedForAfterTheMicrophonePromptIsAnswered() async {
        let (actions, permissions) = makeActions()

        await actions.askAtLaunch()

        #expect(recorder.events == ["microphone prompt answered", "accessibility prompt"])
        #expect(permissions.microphoneGranted)
    }

    @Test func missingAccessibilityIsAskedForWhenTheMicrophoneWasDecidedBefore() async {
        let (actions, _) = makeActions(microphone: .denied)

        await actions.askAtLaunch()

        #expect(recorder.events == ["accessibility prompt"])
    }

    @Test func trustedAppIsNotAsked() async {
        let (actions, permissions) = makeActions(microphone: .authorized, trusted: true)

        await actions.askAtLaunch()

        #expect(recorder.events.isEmpty)
        #expect(permissions.allPermissionsGranted)
    }

    @Test func accessibilityIsAskedForOncePerLaunch() async {
        let (actions, _) = makeActions(microphone: .authorized)

        await actions.askAtLaunch()
        await actions.askAtLaunch()

        #expect(recorder.events == ["accessibility prompt"])
    }

    @Test func theRecheckMomentsNeverAsk() async {
        let (actions, permissions) = makeActions(microphone: .authorized)
        await actions.askAtLaunch()
        let center = NotificationCenter()
        let rechecks = PermissionRechecks(center: center) { permissions.recheck() }

        center.post(name: NSApplication.didBecomeActiveNotification, object: nil)
        center.post(name: NSWindow.didBecomeKeyNotification, object: nil)
        permissions.recheck()

        #expect(recorder.events == ["accessibility prompt"])
        withExtendedLifetime(rechecks) {}
    }
}
