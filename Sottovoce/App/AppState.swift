import SwiftUI
import Combine

/// Global application state container
@MainActor
final class AppState: ObservableObject {
    static let shared = AppState()
    
    // MARK: - Published State
    @Published var transcriptionState: TranscriptionState = .idle
    @Published var lastTranscription: String = ""
    @Published var errorMessage: String?
    @Published var modelLoadProgress: Double = 0.0
    @Published var isModelLoaded: Bool = false
    
    // MARK: - Settings forwarded to `preferences`
    var selectedModel: String {
        get { preferences.selectedModel }
        set { preferences.selectedModel = newValue }
    }
    var language: String {
        get { preferences.language }
        set { preferences.language = newValue }
    }
    var useSimulateKeypresses: Bool {
        get { preferences.useSimulateKeypresses }
        set { preferences.useSimulateKeypresses = newValue }
    }
    var customVocabulary: [String] {
        get { preferences.customVocabulary }
        set { preferences.customVocabulary = newValue }
    }
    var muteAudioWhileRecording: Bool {
        get { preferences.muteAudioWhileRecording }
        set { preferences.muteAudioWhileRecording = newValue }
    }
    var showOverlayIndicator: Bool {
        get { preferences.showOverlayIndicator }
        set { preferences.showOverlayIndicator = newValue }
    }
    var proxyEnabled: Bool {
        get { preferences.proxyEnabled }
        set { preferences.proxyEnabled = newValue }
    }
    var proxyHost: String {
        get { preferences.proxyHost }
        set { preferences.proxyHost = newValue }
    }
    var proxyPort: String {
        get { preferences.proxyPort }
        set { preferences.proxyPort = newValue }
    }
    var proxyType: ProxyType {
        get { preferences.proxyType }
        set { preferences.proxyType = newValue }
    }
    
    /// Returns custom vocabulary as a prompt string for the transcription model
    var vocabularyPrompt: String? {
        guard !customVocabulary.isEmpty else { return nil }
        return customVocabulary.joined(separator: ", ")
    }
    
    // MARK: - Services
    let preferences: Preferences
    let permissionsService: PermissionsService
    let audioService: AudioCaptureService
    let transcriptionService: TranscriptionService
    let textInjectionService: TextInjectionService
    let audioMuteService: AudioMuteService
    let coordinator: TranscriptionCoordinator
    
    private let proxyEnvironment: ProxyEnvironment
    private var cancellables = Set<AnyCancellable>()
    
    /// `defaults` holds the settings and `environment` receives the proxy variables;
    /// the app uses the standard domain and the process environment.
    init(defaults: UserDefaults = .standard, environment: any EnvironmentWriting = ProcessEnvironment()) {
        self.preferences = Preferences(defaults: defaults)
        self.proxyEnvironment = ProxyEnvironment(environment: environment)
        
        self.permissionsService = PermissionsService()
        self.audioService = AudioCaptureService()
        self.transcriptionService = TranscriptionService()
        self.textInjectionService = TextInjectionService()
        self.audioMuteService = AudioMuteService()
        self.coordinator = TranscriptionCoordinator()
        
        coordinator.configure(
            appState: self,
            audioService: audioService,
            transcriptionService: transcriptionService,
            textInjectionService: textInjectionService,
            audioMuteService: audioMuteService
        )
        
        Task {
            for await progress in transcriptionService.loadProgressStream {
                self.modelLoadProgress = progress
            }
        }
        
        preferences.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)
        preferences.proxyEdits
            .sink { [proxyEnvironment] proxy in proxyEnvironment.apply(proxy) }
            .store(in: &cancellables)
        proxyEnvironment.apply(preferences.proxy)
    }
}
