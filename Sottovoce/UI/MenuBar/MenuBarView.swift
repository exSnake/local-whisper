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
    /// The name System Settings shows for the Accessibility permission.
    let accessibilityName: AccessibilityPermissionName
    /// The update check and its setting.
    @ObservedObject var updates: UpdateController
    /// Puts the given text on the clipboard.
    let copyToClipboard: (String) -> CopyFeedback
    /// Checks for updates.
    let checkForUpdates: () -> Void
    /// Opens the Settings window.
    let openSettings: () -> Void
    /// Quits the app.
    let quit: () -> Void

    var body: some View {
        PopoverContent(
            status: MenuBarStatus(session: session, models: models, preferences: preferences, permissions: permissionStatus, recovery: recovery, accessibilityName: accessibilityName),
            keycaps: shortcuts.keycaps,
            indicator: indicator,
            permissions: permissions,
            updates: updates.controls,
            copyToClipboard: copyToClipboard,
            checkForUpdates: checkForUpdates,
            openSettings: openSettings,
            quit: quit
        )
    }
}
