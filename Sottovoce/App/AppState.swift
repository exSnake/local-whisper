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
    
    // MARK: - Settings (stored in UserDefaults)
    @Published var selectedModel: String {
        didSet { defaults.set(selectedModel, forKey: "selectedModel") }
    }
    @Published var language: String {
        didSet { defaults.set(language, forKey: "language") }
    }
    @Published var useClipboardFallback: Bool {
        didSet { defaults.set(useClipboardFallback, forKey: "useClipboardFallback") }
    }
    @Published var useSimulateKeypresses: Bool {
        didSet { defaults.set(useSimulateKeypresses, forKey: "useSimulateKeypresses") }
    }
    @Published var customVocabulary: [String] {
        didSet { defaults.set(customVocabulary, forKey: "customVocabulary") }
    }
    @Published var muteAudioWhileRecording: Bool {
        didSet { defaults.set(muteAudioWhileRecording, forKey: "muteAudioWhileRecording") }
    }
    @Published var showOverlayIndicator: Bool {
        didSet { defaults.set(showOverlayIndicator, forKey: "showOverlayIndicator") }
    }
    
    // MARK: - Proxy Settings
    @Published var proxyEnabled: Bool {
        didSet { 
            defaults.set(proxyEnabled, forKey: "proxyEnabled")
            applyProxySettings()
        }
    }
    @Published var proxyHost: String {
        didSet { 
            defaults.set(proxyHost, forKey: "proxyHost")
            applyProxySettings()
        }
    }
    @Published var proxyPort: String {
        didSet { 
            defaults.set(proxyPort, forKey: "proxyPort")
            applyProxySettings()
        }
    }
    @Published var proxyType: ProxyType {
        didSet { 
            defaults.set(proxyType.rawValue, forKey: "proxyType")
            applyProxySettings()
        }
    }
    
    enum ProxyType: String, CaseIterable {
        case http = "HTTP"
        case https = "HTTPS"
        case socks5 = "SOCKS5"
    }
    
    /// Apply proxy settings to environment variables
    func applyProxySettings() {
        if proxyEnabled && !proxyHost.isEmpty && !proxyPort.isEmpty {
            let proxyURL: String
            switch proxyType {
            case .http:
                proxyURL = "http://\(proxyHost):\(proxyPort)"
                environment.set("HTTP_PROXY", to: proxyURL)
                environment.set("http_proxy", to: proxyURL)
            case .https:
                proxyURL = "http://\(proxyHost):\(proxyPort)"
                environment.set("HTTPS_PROXY", to: proxyURL)
                environment.set("https_proxy", to: proxyURL)
                environment.set("HTTP_PROXY", to: proxyURL)
                environment.set("http_proxy", to: proxyURL)
            case .socks5:
                proxyURL = "socks5://\(proxyHost):\(proxyPort)"
                environment.set("ALL_PROXY", to: proxyURL)
                environment.set("all_proxy", to: proxyURL)
            }
            print("[AppState] Proxy configured: \(proxyType.rawValue) \(proxyHost):\(proxyPort)")
        } else {
            // Clear proxy environment variables
            environment.unset("HTTP_PROXY")
            environment.unset("http_proxy")
            environment.unset("HTTPS_PROXY")
            environment.unset("https_proxy")
            environment.unset("ALL_PROXY")
            environment.unset("all_proxy")
            print("[AppState] Proxy disabled")
        }
    }
    
    /// Returns custom vocabulary as a prompt string for the transcription model
    var vocabularyPrompt: String? {
        guard !customVocabulary.isEmpty else { return nil }
        return customVocabulary.joined(separator: ", ")
    }
    
    // MARK: - Services
    let permissionsService: PermissionsService
    let audioService: AudioCaptureService
    let transcriptionService: TranscriptionService
    let textInjectionService: TextInjectionService
    let audioMuteService: AudioMuteService
    let coordinator: TranscriptionCoordinator
    
    private let defaults: UserDefaults
    private let environment: any EnvironmentWriting
    
    /// `defaults` holds the settings and `environment` receives the proxy variables;
    /// the app uses the standard domain and the process environment.
    init(defaults: UserDefaults = .standard, environment: any EnvironmentWriting = ProcessEnvironment()) {
        self.defaults = defaults
        self.environment = environment
        
        // Load settings from UserDefaults
        self.selectedModel = Self.savedModel(in: defaults)
        self.language = defaults.string(forKey: "language") ?? "en"
        self.useClipboardFallback = defaults.object(forKey: "useClipboardFallback") as? Bool ?? true
        self.useSimulateKeypresses = defaults.object(forKey: "useSimulateKeypresses") as? Bool ?? false
        self.customVocabulary = defaults.stringArray(forKey: "customVocabulary") ?? []
        self.muteAudioWhileRecording = defaults.object(forKey: "muteAudioWhileRecording") as? Bool ?? true
        self.showOverlayIndicator = defaults.object(forKey: "showOverlayIndicator") as? Bool ?? true
        
        // Load proxy settings
        self.proxyEnabled = defaults.bool(forKey: "proxyEnabled")
        self.proxyHost = defaults.string(forKey: "proxyHost") ?? "127.0.0.1"
        self.proxyPort = defaults.string(forKey: "proxyPort") ?? "1087"
        if let proxyTypeRaw = defaults.string(forKey: "proxyType"),
           let type = ProxyType(rawValue: proxyTypeRaw) {
            self.proxyType = type
        } else {
            self.proxyType = .http
        }
        
        self.permissionsService = PermissionsService()
        self.audioService = AudioCaptureService()
        self.transcriptionService = TranscriptionService()
        self.textInjectionService = TextInjectionService()
        self.audioMuteService = AudioMuteService()
        self.coordinator = TranscriptionCoordinator()
        
        // Inject dependencies after init
        coordinator.configure(
            appState: self,
            audioService: audioService,
            transcriptionService: transcriptionService,
            textInjectionService: textInjectionService,
            audioMuteService: audioMuteService
        )
        
        // Observe transcription service state
        Task {
            for await progress in transcriptionService.loadProgressStream {
                self.modelLoadProgress = progress
            }
        }
        
        // Apply proxy settings on startup
        applyProxySettings()
    }
    
    /// The saved model, or the default when none is saved or the saved one is no longer offered.
    private static func savedModel(in defaults: UserDefaults) -> String {
        guard let saved = defaults.string(forKey: "selectedModel"),
              WhisperModelOption.isOffered(saved) else {
            return TranscriptionService.defaultModel
        }
        return saved
    }
}
