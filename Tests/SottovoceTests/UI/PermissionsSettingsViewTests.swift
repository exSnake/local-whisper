import SwiftUI
import Testing
@testable import Sottovoce

@MainActor
struct PermissionsSettingsViewTests {
    @Test func redrawsOnTheSameObjectsAsBeforeTheyWereSplitFromAppState() {
        let view = PermissionsSettingsView(permissions: PermissionActions(
            permissions: PermissionsService(
                microphoneStatus: { .denied },
                requestMicrophoneAccess: { false },
                isAccessibilityTrusted: { false }
            ),
            openURL: { _ in },
            promptForAccessibility: {}
        ))

        let observed = Mirror(reflecting: view).children.map { String(describing: type(of: $0.value)) }

        #expect(observed.contains("EnvironmentObject<AppState>"))
        #expect(observed.contains("EnvironmentObject<Preferences>"))
        #expect(observed.contains("EnvironmentObject<ModelController>"))
        #expect(!observed.contains("EnvironmentObject<PermissionsService>"))
    }
}
