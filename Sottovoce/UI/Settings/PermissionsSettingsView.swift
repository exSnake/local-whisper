import SwiftUI

struct PermissionsSettingsView: View {
    // Unread: their publications redraw the rows, which read the permission state on each redraw.
    @EnvironmentObject var session: DictationSession
    @EnvironmentObject var preferences: Preferences
    @EnvironmentObject var models: ModelController
    let permissions: PermissionActions
    /// Read on each redraw for the permission rows.
    let permissionStatus: PermissionsService
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Permissions")
                        .font(.title2)
                        .fontWeight(.semibold)
                    Text("Sottovoce needs these permissions to work properly.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                
                VStack(spacing: 0) {
                    PermissionRow(
                        icon: "mic.fill",
                        iconColor: .red,
                        title: "Microphone",
                        description: "Required to capture your voice for transcription",
                        isGranted: permissionStatus.microphoneGranted,
                        action: permissions.grantMicrophone
                    )
                    
                    Divider()
                        .padding(.leading, 56)
                    
                    PermissionRow(
                        icon: "accessibility",
                        iconColor: .blue,
                        title: "Accessibility",
                        description: "Required for global shortcuts and auto-paste",
                        isGranted: permissionStatus.accessibilityGranted,
                        action: permissions.grantAccessibility
                    )
                }
                .background(Color(nsColor: .controlBackgroundColor))
                .cornerRadius(12)
                
                Button {
                    Task {
                        await permissions.refresh()
                    }
                } label: {
                    Label("Refresh Status", systemImage: "arrow.clockwise")
                }
                .buttonStyle(.bordered)
                
                Spacer()
            }
            .padding(24)
        }
    }
}
