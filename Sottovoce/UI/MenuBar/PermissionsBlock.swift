import SwiftUI

/// The Microphone and Accessibility rows, shown while either permission is off or the shortcut
/// waits for Sottovoce to be reopened.
struct PermissionsBlock: View {
    let microphoneGranted: Bool
    let accessibilityGranted: Bool
    /// The name System Settings shows for the Accessibility permission.
    let accessibilityTitle: String
    /// Shows the note asking to quit and reopen Sottovoce.
    let needsRelaunch: Bool
    let permissions: PermissionActions

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            PopoverSectionTitle(text: "Permissions")
            VStack(spacing: 0) {
                MenuPermissionRow(
                    symbol: "mic.fill",
                    title: "Microphone",
                    detail: "Records your voice.",
                    granted: microphoneGranted,
                    action: permissions.grantMicrophone
                )
                Divider()
                MenuPermissionRow(
                    symbol: "accessibility",
                    title: accessibilityTitle,
                    detail: "Listens for the shortcut and inserts text.",
                    granted: accessibilityGranted,
                    action: permissions.grantAccessibility
                )
            }
            .popoverCard(padded: false)
            if needsRelaunch {
                Text("Quit and reopen Sottovoce to turn on the shortcut.")
                    .font(.system(size: PopoverMetrics.statusSize))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 2)
            }
        }
    }
}
