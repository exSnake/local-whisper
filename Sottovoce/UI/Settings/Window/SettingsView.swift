import SwiftUI

/// The Settings window content, with every pane wired to the app's controllers.
struct SettingsView: View {
    let permissions: PermissionActions
    let permissionStatus: PermissionsService
    let recovery: PermissionRecovery
    let shortcuts: ShortcutController
    /// The name System Settings shows for the Accessibility permission.
    let accessibilityName: AccessibilityPermissionName
    let version: AppVersion
    let updates: UpdateController
    @State private var pane: SettingsPane = .dictation

    var body: some View {
        SettingsLayout(selection: $pane, detail: detail)
    }

    @ViewBuilder
    private var detail: some View {
        switch pane {
        case .dictation: DictationSettingsView(shortcuts: shortcuts)
        case .model: ModelSettingsView()
        case .vocabulary: VocabularySettingsView()
        case .permissions: PermissionsSettingsView(permissions: permissions, permissionStatus: permissionStatus, recovery: recovery, accessibilityName: accessibilityName)
        case .about: AboutView(version: version, updates: updates)
        }
    }
}
