import SwiftUI

/// The Microphone and Accessibility rows, shown while either permission is off.
struct PermissionsBlock: View {
    let microphoneGranted: Bool
    let accessibilityGranted: Bool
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
                    title: "Accessibility",
                    detail: "Listens for the shortcut and inserts text.",
                    granted: accessibilityGranted,
                    action: permissions.grantAccessibility
                )
            }
            .popoverCard(padded: false)
            if !accessibilityGranted {
                Text("Quit and reopen Sottovoce after allowing Accessibility.")
                    .font(.system(size: PopoverMetrics.statusSize))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 2)
            }
        }
    }
}
