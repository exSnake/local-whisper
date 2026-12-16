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
    
    // MARK: - Model state forwarded to `modelController`
    var modelLoadProgress: Double {
        modelController.loadProgress
    }
    var isModelLoaded: Bool {
        modelController.isModelLoaded
    }
    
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
        get { preferences.vocabulary.terms }
        set { preferences.vocabulary = Vocabulary(terms: newValue) }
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
    
    var vocabularyPrompt: String? {
        preferences.vocabulary.prompt
    }
    
    // MARK: - Services
    let preferences: Preferences
    let permissionsService: PermissionsService
    let audioService: AudioCaptureService
    let transcriptionEngine: any TranscriptionEngine
    let modelController: ModelController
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
        self.transcriptionEngine = WhisperEngine()
        self.modelController = ModelController(
            engine: transcriptionEngine,
            preferences: preferences,
            catalog: WhisperModelOption.all,
            report: DiagnosticLog.app.report
        )
        self.textInjectionService = TextInjectionService()
        self.audioMuteService = AudioMuteService()
        self.coordinator = TranscriptionCoordinator()
        
        coordinator.configure(
            appState: self,
            audioService: audioService,
            transcriptionEngine: transcriptionEngine,
            textInjectionService: textInjectionService,
            audioMuteService: audioMuteService
        )
        
        preferences.objectWillChange
            .merge(with: modelController.objectWillChange)
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)
        preferences.proxyEdits
            .sink { [proxyEnvironment] proxy in proxyEnvironment.apply(proxy) }
            .store(in: &cancellables)
        proxyEnvironment.apply(preferences.proxy)
    }
}
