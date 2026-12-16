import SwiftUI

/// The content of the menu bar popover, following the app's dictation, model and permission state.
struct MenuBarView: View {
    @EnvironmentObject var session: DictationSession
    @EnvironmentObject var preferences: Preferences
    @EnvironmentObject var models: ModelController
    @ObservedObject var permissionStatus: PermissionsService
    @ObservedObject var recovery: PermissionRecovery
    let permissions: PermissionActions
    /// The indicator model shared with the on-screen pill.
    let indicator: OverlayModel
    /// The shortcut's keycaps, read on each redraw.
    let keycaps: () -> [Keycap]
    /// Puts the given text on the clipboard.
    let copyToClipboard: (String) -> Void
    /// Opens the Settings window.
    let openSettings: () -> Void
    /// Quits the app.
    let quit: () -> Void

    var body: some View {
        PopoverContent(
            status: MenuBarStatus(session: session, models: models, preferences: preferences, permissions: permissionStatus, recovery: recovery),
            keycaps: keycaps(),
            indicator: indicator,
            permissions: permissions,
            copyToClipboard: copyToClipboard,
            openSettings: openSettings,
            quit: quit
        )
    }
}
