import SwiftUI

struct PermissionsSettingsView: View {
    @EnvironmentObject var appState: AppState
    // Unread: their publications redraw the grant rows, which read the permission state through AppState.
    @EnvironmentObject var preferences: Preferences
    @EnvironmentObject var models: ModelController
    let permissions: PermissionActions
    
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
                        isGranted: appState.permissionsService.microphoneGranted,
                        action: permissions.grantMicrophone
                    )
                    
                    Divider()
                        .padding(.leading, 56)
                    
                    PermissionRow(
                        icon: "accessibility",
                        iconColor: .blue,
                        title: "Accessibility",
                        description: "Required for global shortcuts and auto-paste",
                        isGranted: appState.permissionsService.accessibilityGranted,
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
