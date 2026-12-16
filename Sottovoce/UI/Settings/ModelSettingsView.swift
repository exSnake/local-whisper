import SwiftUI

struct ModelSettingsView: View {
    @EnvironmentObject var preferences: Preferences
    @EnvironmentObject var models: ModelController
    @State private var isReloading = false
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Model")
                        .font(.title2)
                        .fontWeight(.semibold)
                    Text("Choose a model based on your needs. Larger models are more accurate but slower.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(models.isModelLoaded ? Color.green.opacity(0.2) : Color.yellow.opacity(0.2))
                            .frame(width: 40, height: 40)
                        Image(systemName: models.isModelLoaded ? "checkmark.circle.fill" : "arrow.down.circle.fill")
                            .font(.title2)
                            .foregroundStyle(models.isModelLoaded ? .green : .yellow)
                    }
                    
                    VStack(alignment: .leading, spacing: 2) {
                        Text(models.isModelLoaded ? "Model Ready" : "Loading Model...")
                            .font(.headline)
                        Text(models.loadedModelID ?? preferences.selectedModel)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    
                    Spacer()
                    
                    if !models.isModelLoaded && models.loadProgress > 0 {
                        ProgressView(value: models.loadProgress)
                            .frame(width: 100)
                    }
                }
                .padding()
                .background(Color(nsColor: .controlBackgroundColor))
                .cornerRadius(12)
                
                VStack(alignment: .leading, spacing: 12) {
                    Text("Select Model")
                        .font(.headline)
                    
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        ForEach(models.catalog, id: \.id) { model in
                            ModelCard(
                                model: model,
                                isSelected: preferences.selectedModel == model.id,
                                isLoaded: models.isModelLoaded && models.loadedModelID == model.id,
                                isLoading: isReloading && preferences.selectedModel == model.id
                            ) {
                                selectModel(model.id)
                            }
                        }
                    }
                }
                
                VStack(alignment: .leading, spacing: 12) {
                    Text("Language")
                        .font(.headline)
                    
                    Picker("", selection: $preferences.language) {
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
                    .disabled(!acceptsLanguageChoice)
                    
                    if !acceptsLanguageChoice, let model = models.currentOption {
                        Text("\(model.name) detects the language of each recording.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                
                VStack(alignment: .leading, spacing: 12) {
                    Text("Recording Options")
                        .font(.headline)
                    
                    Toggle(isOn: $preferences.muteAudioWhileRecording) {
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
                    
                    Toggle("Show on-screen indicator", isOn: $preferences.showOverlayIndicator)
                        .toggleStyle(.switch)
                        .padding()
                        .background(Color(nsColor: .controlBackgroundColor))
                        .cornerRadius(12)
                }
                
                VStack(alignment: .leading, spacing: 12) {
                    Text("Text Injection")
                        .font(.headline)
                    
                    Toggle(isOn: $preferences.useSimulateKeypresses) {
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
    
    private var acceptsLanguageChoice: Bool {
        models.currentOption?.acceptsLanguageChoice ?? true
    }
    
    private func selectModel(_ modelId: String) {
        if models.select(modelId, onReloaded: { isReloading = false }) != nil {
            isReloading = true
        }
    }
}
