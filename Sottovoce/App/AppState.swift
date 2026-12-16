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
                setenv("HTTP_PROXY", proxyURL, 1)
                setenv("http_proxy", proxyURL, 1)
            case .https:
                proxyURL = "http://\(proxyHost):\(proxyPort)"
                setenv("HTTPS_PROXY", proxyURL, 1)
                setenv("https_proxy", proxyURL, 1)
                setenv("HTTP_PROXY", proxyURL, 1)
                setenv("http_proxy", proxyURL, 1)
            case .socks5:
                proxyURL = "socks5://\(proxyHost):\(proxyPort)"
                setenv("ALL_PROXY", proxyURL, 1)
                setenv("all_proxy", proxyURL, 1)
            }
            print("[AppState] Proxy configured: \(proxyType.rawValue) \(proxyHost):\(proxyPort)")
        } else {
            // Clear proxy environment variables
            unsetenv("HTTP_PROXY")
            unsetenv("http_proxy")
            unsetenv("HTTPS_PROXY")
            unsetenv("https_proxy")
            unsetenv("ALL_PROXY")
            unsetenv("all_proxy")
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
    
    /// `defaults` holds the settings; the app uses the standard domain.
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        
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
