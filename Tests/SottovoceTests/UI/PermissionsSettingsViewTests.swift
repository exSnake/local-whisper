import SwiftUI
import Testing
@testable import Sottovoce

/// The permission views redraw on the permission state itself, so a grant shows as soon as it is read.
@MainActor
struct PermissionsSettingsViewTests {
    private let permissions = PermissionsService(
        microphoneStatus: { .denied },
        requestMicrophoneAccess: { false },
        isAccessibilityTrusted: { false }
    )

    private var recovery: PermissionRecovery {
        PermissionRecovery(
            permissions: permissions,
            isModelMissing: { false },
            loadModel: {},
            isShortcutActive: { false },
            startShortcut: { false }
        )
    }

    private var actions: PermissionActions {
        PermissionActions(permissions: permissions, openURL: { _ in }, promptForAccessibility: {})
    }

    private func observedTypes(of view: Any) -> [String] {
        Mirror(reflecting: view).children.map { String(describing: type(of: $0.value)) }
    }

    @Test func thePermissionsPaneObservesThePermissionsAndTheRecovery() {
        let view = PermissionsSettingsView(permissions: actions, permissionStatus: permissions, recovery: recovery)

        #expect(observedTypes(of: view) == ["PermissionActions", "ObservedObject<PermissionsService>", "ObservedObject<PermissionRecovery>"])
    }

    @Test func thePopoverObservesThePermissionsAndTheRecovery() {
        let view = MenuBarView(
            permissionStatus: permissions,
            recovery: recovery,
            permissions: actions,
            indicator: OverlayModel(),
            keycaps: { [] },
            copyToClipboard: { _ in },
            openSettings: {},
            quit: {}
        )

        let observed = observedTypes(of: view)
        #expect(observed.contains("ObservedObject<PermissionsService>"))
        #expect(observed.contains("ObservedObject<PermissionRecovery>"))
    }
}
