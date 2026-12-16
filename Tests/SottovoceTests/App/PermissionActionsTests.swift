import AVFoundation
import Foundation
import Testing
@testable import Sottovoce

@MainActor
struct PermissionActionsTests {
    private let recorder = EventRecorder()

    private func makeActions(permissions: PermissionsService? = nil) -> PermissionActions {
        PermissionActions(
            permissions: permissions ?? PermissionsService(
                microphoneStatus: { .denied },
                requestMicrophoneAccess: { false },
                isAccessibilityTrusted: { false }
            ),
            openURL: { [recorder] in recorder.record("open \($0.absoluteString)") },
            promptForAccessibility: { [recorder] in recorder.record("accessibility prompt") }
        )
    }

    @Test func grantingTheMicrophoneOpensItsSystemSettingsPane() {
        makeActions().grantMicrophone()
        #expect(recorder.events == ["open x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone"])
    }

    @Test func grantingAccessibilityShowsTheSystemPrompt() {
        makeActions().grantAccessibility()
        #expect(recorder.events == ["accessibility prompt"])
    }

    @Test func refreshOnlyChecksAgain() async {
        let recorder = recorder
        let permissions = PermissionsService(
            microphoneStatus: {
                recorder.record("microphone status")
                return .authorized
            },
            requestMicrophoneAccess: { false },
            isAccessibilityTrusted: {
                recorder.record("accessibility")
                return true
            }
        )
        await makeActions(permissions: permissions).refresh()

        #expect(recorder.events == ["microphone status", "accessibility"])
        #expect(permissions.allPermissionsGranted)
    }
}
