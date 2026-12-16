import SwiftUI

struct MenuBarView: View {
    @EnvironmentObject var session: DictationSession
    @EnvironmentObject var preferences: Preferences
    @EnvironmentObject var models: ModelController
    let permissions: PermissionActions
    /// Read on each redraw for the permission rows.
    let permissionStatus: PermissionsService
    /// The shortcut as shown to the user, read on each redraw.
    let shortcutLabel: () -> String
    /// Puts the given text on the clipboard.
    let copyToClipboard: (String) -> Void
    /// Opens the Settings window.
    let openSettings: () -> Void
    /// Quits the app.
    let quit: () -> Void
    
    var body: some View {
        VStack(spacing: 16) {
            headerSection
            
            Divider()
            
            statusSection
            
            if !permissionStatus.allPermissionsGranted {
                Divider()
                permissionsSection
            }
            
            Divider()
            
            if !session.lastTranscription.isEmpty {
                lastTranscriptionSection
                Divider()
            }
            
            shortcutSection
            
            Divider()
            
            actionsSection
        }
        .padding()
        .frame(width: 320)
    }
    
    // MARK: - Header
    private var headerSection: some View {
        HStack {
            Text("🎙️")
                .font(.title2)
            
            Text("Sottovoce")
                .font(.headline)
            
            Spacer()
            
            statusBadge
        }
    }
    
    private var statusBadge: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(statusColor)
                .frame(width: 8, height: 8)
            
            Text(session.state.description)
                .font(.caption)
                .foregroundColor(.secondary)
        }
    }
    
    private var statusColor: Color {
        switch session.state {
        case .idle:
            return models.isModelLoaded ? .green : .yellow
        case .recording:
            return .red
        case .transcribing:
            return .blue
        case .error:
            return .orange
        }
    }
    
    // MARK: - Status Section
    private var statusSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: models.isModelLoaded ? "checkmark.circle.fill" : "arrow.down.circle")
                    .foregroundColor(models.isModelLoaded ? .green : .orange)
                
                if models.isModelLoaded {
                    Text("Model loaded: \(models.loadedModelID ?? preferences.selectedModel)")
                        .font(.caption)
                } else if models.loadProgress > 0 {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Loading model...")
                            .font(.caption)
                        ProgressView(value: models.loadProgress)
                            .progressViewStyle(.linear)
                    }
                } else {
                    Text("Model not loaded")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
            }
            
            if let error = session.errorMessage {
                HStack {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(.orange)
                    Text(error)
                        .font(.caption)
                        .foregroundColor(.orange)
                }
            }
        }
    }
    
    // MARK: - Permissions Section
    private var permissionsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Permissions Required")
                .font(.caption)
                .fontWeight(.semibold)
            
            MenuPermissionRow(
                icon: "mic.fill",
                title: "Microphone",
                granted: permissionStatus.microphoneGranted,
                action: permissions.grantMicrophone
            )
            
            MenuPermissionRow(
                icon: "accessibility",
                title: "Accessibility",
                granted: permissionStatus.accessibilityGranted,
                action: permissions.grantAccessibility
            )
        }
    }
    
    // MARK: - Last Transcription
    @State private var showCopiedFeedback = false
    
    private var lastTranscriptionSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Last Transcription")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Spacer()
                
                if showCopiedFeedback {
                    Text("Copied!")
                        .font(.caption)
                        .foregroundColor(.green)
                        .transition(.opacity)
                }
            }
            
            Button(action: copyTranscriptionToClipboard) {
                Text(session.lastTranscription)
                    .font(.body)
                    .lineLimit(3)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(8)
                    .background(Color.secondary.opacity(0.1))
                    .cornerRadius(6)
            }
            .buttonStyle(.plain)
            .help("Click to copy to clipboard")
            
            Text("Click to copy")
                .font(.caption2)
                .foregroundColor(.secondary)
        }
    }
    
    private func copyTranscriptionToClipboard() {
        copyToClipboard(session.lastTranscription)
        
        withAnimation {
            showCopiedFeedback = true
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            withAnimation {
                showCopiedFeedback = false
            }
        }
    }
    
    // MARK: - Shortcut Section
    private var shortcutSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Keyboard Shortcut")
                .font(.caption)
                .foregroundColor(.secondary)
            
            HStack {
                Text(shortcutLabel())
                    .font(.system(.body, design: .monospaced))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.secondary.opacity(0.2))
                    .cornerRadius(4)
                
                Spacer()
                
                Text("Hold to record")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
    }
    
    // MARK: - Actions Section
    private var actionsSection: some View {
        HStack {
            Button("Settings...", action: openSettings)
            .buttonStyle(.plain)
            .foregroundColor(.accentColor)
            
            Spacer()
            
            Button("Quit", action: quit)
            .buttonStyle(.plain)
            .foregroundColor(.secondary)
        }
        .font(.caption)
    }
}
