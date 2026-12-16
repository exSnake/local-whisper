import SwiftUI

/// The Permissions pane wired to the permission state, redrawn whenever it changes.
struct PermissionsSettingsView: View {
    let permissions: PermissionActions
    @ObservedObject var permissionStatus: PermissionsService
    @ObservedObject var recovery: PermissionRecovery
    /// The name System Settings shows for the Accessibility permission.
    let accessibilityName: AccessibilityPermissionName

    var body: some View {
        PermissionsPane(
            microphoneGranted: permissionStatus.microphoneGranted,
            accessibilityGranted: permissionStatus.accessibilityGranted,
            accessibilityTitle: accessibilityName.title,
            needsRelaunch: recovery.needsRelaunch,
            actions: permissions
        )
    }
}
