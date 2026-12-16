import SwiftUI
import Testing
@testable import Sottovoce

@MainActor
struct PermissionsSettingsViewTests {
    @Test func redrawsOnTheSameObjectsAsBeforeTheyWereSplitFromAppState() {
        let permissions = PermissionsService(
            microphoneStatus: { .denied },
            requestMicrophoneAccess: { false },
            isAccessibilityTrusted: { false }
        )
        let view = PermissionsSettingsView(
            permissions: PermissionActions(
                permissions: permissions,
                openURL: { _ in },
                promptForAccessibility: {}
            ),
            permissionStatus: permissions
        )

        let observed = Mirror(reflecting: view).children.map { String(describing: type(of: $0.value)) }

        #expect(observed.contains("EnvironmentObject<DictationSession>"))
        #expect(observed.contains("EnvironmentObject<Preferences>"))
        #expect(observed.contains("EnvironmentObject<ModelController>"))
        #expect(!observed.contains("EnvironmentObject<PermissionsService>"))
        #expect(!observed.contains("ObservedObject<PermissionsService>"))
        #expect(!observed.contains("StateObject<PermissionsService>"))
    }
}
