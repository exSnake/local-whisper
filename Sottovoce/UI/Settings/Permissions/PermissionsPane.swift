import SwiftUI

/// The Microphone and Accessibility permissions, each allowed or with a way to allow it.
struct PermissionsPane: View {
    let microphoneGranted: Bool
    let accessibilityGranted: Bool
    /// The name System Settings shows for the Accessibility permission.
    let accessibilityTitle: String
    /// Shows the note asking to quit and reopen Sottovoce.
    let needsRelaunch: Bool
    let actions: PermissionActions

    var body: some View {
        Form {
            Section {
                PermissionRow(
                    symbol: "mic.fill",
                    title: "Microphone",
                    detail: "Records your voice while you dictate.",
                    isGranted: microphoneGranted,
                    openSettings: actions.grantMicrophone
                )
                PermissionRow(
                    symbol: "accessibility",
                    title: accessibilityTitle,
                    detail: "Listens for the shortcut and inserts text at the cursor.",
                    isGranted: accessibilityGranted,
                    openSettings: actions.grantAccessibility
                )
            } footer: {
                VStack(alignment: .trailing, spacing: 10) {
                    if needsRelaunch {
                        Text("Quit and reopen Sottovoce to turn on the shortcut.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    Button("Check Again") {
                        Task { await actions.refresh() }
                    }
                }
            }
        }
        .formStyle(.grouped)
    }
}
