import SwiftUI
import Combine

/// The dictation session and the services the app is built from.
/// It republishes every change of `session`, so views observing it for the permissions also redraw on dictation changes.
@MainActor
final class AppState: ObservableObject {
    static let shared = AppState()
    
    let session: DictationSession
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
        self.session = DictationSession()
        self.coordinator = TranscriptionCoordinator(dictation: session)
        
        coordinator.configure(
            preferences: preferences,
            permissionsService: permissionsService,
            audioService: audioService,
            transcriptionEngine: transcriptionEngine,
            textInjectionService: textInjectionService,
            audioMuteService: audioMuteService
        )
        
        session.objectWillChange
            .sink { [weak self] in self?.objectWillChange.send() }
            .store(in: &cancellables)
        
        preferences.proxyEdits
            .sink { [proxyEnvironment] proxy in proxyEnvironment.apply(proxy) }
            .store(in: &cancellables)
        proxyEnvironment.apply(preferences.proxy)
    }
}
