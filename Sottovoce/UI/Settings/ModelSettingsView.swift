import SwiftUI

struct ModelSettingsView: View {
    @EnvironmentObject var appState: AppState
    @State private var isReloading = false
    
    private let models = WhisperModelOption.all
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                // Header
                VStack(alignment: .leading, spacing: 4) {
                    Text("Whisper Model")
                        .font(.title2)
                        .fontWeight(.semibold)
                    Text("Choose a model based on your needs. Larger models are more accurate but slower.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                
                // Current Status
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(appState.isModelLoaded ? Color.green.opacity(0.2) : Color.yellow.opacity(0.2))
                            .frame(width: 40, height: 40)
                        Image(systemName: appState.isModelLoaded ? "checkmark.circle.fill" : "arrow.down.circle.fill")
                            .font(.title2)
                            .foregroundStyle(appState.isModelLoaded ? .green : .yellow)
                    }
                    
                    VStack(alignment: .leading, spacing: 2) {
                        Text(appState.isModelLoaded ? "Model Ready" : "Loading Model...")
                            .font(.headline)
                        Text(appState.selectedModel)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    
                    Spacer()
                    
                    if !appState.isModelLoaded && appState.modelLoadProgress > 0 {
                        ProgressView(value: appState.modelLoadProgress)
                            .frame(width: 100)
                    }
                }
                .padding()
                .background(Color(nsColor: .controlBackgroundColor))
                .cornerRadius(12)
                
                // Model Selection
                VStack(alignment: .leading, spacing: 12) {
                    Text("Select Model")
                        .font(.headline)
                    
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        ForEach(models, id: \.id) { model in
                            ModelCard(
                                model: model,
                                isSelected: appState.selectedModel == model.id,
                                isLoading: isReloading && appState.selectedModel == model.id
                            ) {
                                selectModel(model.id)
                            }
                        }
                    }
                }
                
                // Language Selection
                VStack(alignment: .leading, spacing: 12) {
                    Text("Language")
                        .font(.headline)
                    
                    Picker("", selection: $appState.language) {
                        Text("English").tag("en")
                        Text("Auto-detect").tag("")
                        Divider()
                        Text("Chinese").tag("zh")
                        Text("Spanish").tag("es")
                        Text("French").tag("fr")
                        Text("German").tag("de")
                        Text("Italian").tag("it")
                        Text("Japanese").tag("ja")
                        Text("Korean").tag("ko")
                    }
                    .pickerStyle(.menu)
                    .frame(width: 200)
                }
                
                // Recording Options
                VStack(alignment: .leading, spacing: 12) {
                    Text("Recording Options")
                        .font(.headline)
                    
                    Toggle(isOn: $appState.muteAudioWhileRecording) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Mute speakers while recording")
                            Text("Prevents the microphone from picking up audio playing from your speakers")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .toggleStyle(.switch)
                    .padding()
                    .background(Color(nsColor: .controlBackgroundColor))
                    .cornerRadius(12)
                    
                    Toggle("Show on-screen indicator", isOn: $appState.showOverlayIndicator)
                        .toggleStyle(.switch)
                        .padding()
                        .background(Color(nsColor: .controlBackgroundColor))
                        .cornerRadius(12)
                }
                
                // Text Injection
                VStack(alignment: .leading, spacing: 12) {
                    Text("Text Injection")
                        .font(.headline)
                    
                    Toggle(isOn: $appState.useSimulateKeypresses) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Simulate keypresses")
                            Text("Types each character individually instead of pasting. Useful for apps that don't support Cmd+V (e.g., Emacs, terminals).")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .toggleStyle(.switch)
                    .padding()
                    .background(Color(nsColor: .controlBackgroundColor))
                    .cornerRadius(12)
                }
                
                Spacer()
            }
            .padding(24)
        }
    }
    
    private func selectModel(_ modelId: String) {
        guard modelId != appState.selectedModel || !appState.isModelLoaded else { return }
        
        appState.selectedModel = modelId
        isReloading = true
        
        Task {
            await appState.transcriptionService.unloadModel()
            await MainActor.run {
                appState.isModelLoaded = false
            }
            await appState.transcriptionService.loadModel(modelName: modelId)
            let loaded = await appState.transcriptionService.isModelLoaded
            await MainActor.run {
                appState.isModelLoaded = loaded
                isReloading = false
            }
        }
    }
}
