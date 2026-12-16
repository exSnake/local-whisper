import SwiftUI

/// The content of the menu bar popover, following the app's dictation, model, permission and shortcut state.
struct MenuBarView: View {
    @EnvironmentObject var session: DictationSession
    @EnvironmentObject var preferences: Preferences
    @EnvironmentObject var models: ModelController
    @ObservedObject var permissionStatus: PermissionsService
    @ObservedObject var recovery: PermissionRecovery
    let permissions: PermissionActions
    /// The indicator model shared with the on-screen pill.
    let indicator: OverlayModel
    /// The shortcut in use, shared with Settings.
    @ObservedObject var shortcuts: ShortcutController
    /// Puts the given text on the clipboard.
    let copyToClipboard: (String) -> CopyFeedback
    /// Opens the Settings window.
    let openSettings: () -> Void
    /// Quits the app.
    let quit: () -> Void

    var body: some View {
        PopoverContent(
            status: MenuBarStatus(session: session, models: models, preferences: preferences, permissions: permissionStatus, recovery: recovery),
            keycaps: shortcuts.keycaps,
            indicator: indicator,
            permissions: permissions,
            copyToClipboard: copyToClipboard,
            openSettings: openSettings,
            quit: quit
        )
    }
}
