import SwiftUI
import Combine

/// The published state of the current dictation and the services the app is built from.
@MainActor
final class AppState: ObservableObject {
    static let shared = AppState()
    
    // MARK: - Published State
    @Published var transcriptionState: TranscriptionState = .idle
    @Published var lastTranscription: String = ""
    @Published var errorMessage: String?
    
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
        self.transcriptionEngine = EngineSwitch(
            engines: [.whisper: WhisperEngine(), .parakeet: ParakeetEngine()],
            catalog: ModelOption.all
        )
        self.modelController = ModelController(
            engine: transcriptionEngine,
            preferences: preferences,
            catalog: ModelOption.all,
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
        
        preferences.proxyEdits
            .sink { [proxyEnvironment] proxy in proxyEnvironment.apply(proxy) }
            .store(in: &cancellables)
        proxyEnvironment.apply(preferences.proxy)
    }
}
