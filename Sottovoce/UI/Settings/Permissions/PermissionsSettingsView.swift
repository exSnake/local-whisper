import SwiftUI

/// The Permissions pane wired to the permission state, read again on each redraw.
struct PermissionsSettingsView: View {
    // Unread: their publications redraw the rows, which read the permission state on each redraw.
    @EnvironmentObject var session: DictationSession
    @EnvironmentObject var preferences: Preferences
    @EnvironmentObject var models: ModelController
    let permissions: PermissionActions
    /// Read on each redraw for the permission rows.
    let permissionStatus: PermissionsService

    var body: some View {
        PermissionsPane(
            microphoneGranted: permissionStatus.microphoneGranted,
            accessibilityGranted: permissionStatus.accessibilityGranted,
            actions: permissions
        )
    }
}
