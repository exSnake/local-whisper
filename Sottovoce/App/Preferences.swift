import Combine
import Foundation

/// The user's settings, read from a defaults domain at creation and written back on every change.
/// Creating it writes nothing.
@MainActor
final class Preferences: ObservableObject {
    @Published var selectedModel: String {
        didSet { defaults.set(selectedModel, forKey: "selectedModel") }
    }
    /// A language code, or an empty string to let the model detect the language.
    @Published var language: String {
        didSet { defaults.set(language, forKey: "language") }
    }
    @Published var useSimulateKeypresses: Bool {
        didSet { defaults.set(useSimulateKeypresses, forKey: "useSimulateKeypresses") }
    }
    @Published var vocabulary: Vocabulary {
        didSet { defaults.set(vocabulary.terms, forKey: "customVocabulary") }
    }
    @Published var muteAudioWhileRecording: Bool {
        didSet { defaults.set(muteAudioWhileRecording, forKey: "muteAudioWhileRecording") }
    }
    @Published var showOverlayIndicator: Bool {
        didSet { defaults.set(showOverlayIndicator, forKey: "showOverlayIndicator") }
    }
    @Published var proxyEnabled: Bool {
        didSet {
            defaults.set(proxyEnabled, forKey: "proxyEnabled")
            proxyChanges.send(proxy)
        }
    }
    @Published var proxyHost: String {
        didSet {
            defaults.set(proxyHost, forKey: "proxyHost")
            proxyChanges.send(proxy)
        }
    }
    @Published var proxyPort: String {
        didSet {
            defaults.set(proxyPort, forKey: "proxyPort")
            proxyChanges.send(proxy)
        }
    }
    @Published var proxyType: ProxyType {
        didSet {
            defaults.set(proxyType.rawValue, forKey: "proxyType")
            proxyChanges.send(proxy)
        }
    }

    /// The proxy as currently set.
    var proxy: ProxySettings {
        ProxySettings(isEnabled: proxyEnabled, host: proxyHost, port: proxyPort, type: proxyType)
    }

    /// Publishes `proxy` each time one of its fields is changed and stored.
    var proxyEdits: AnyPublisher<ProxySettings, Never> {
        proxyChanges.eraseToAnyPublisher()
    }

    private let defaults: UserDefaults
    private let proxyChanges = PassthroughSubject<ProxySettings, Never>()

    /// Reads the settings saved in `defaults`, falling back to the defaults of a new install.
    init(defaults: UserDefaults) {
        self.defaults = defaults
        let language = defaults.string(forKey: "language") ?? "en"
        self.language = language
        selectedModel = Self.savedModel(in: defaults, language: language)
        useSimulateKeypresses = defaults.object(forKey: "useSimulateKeypresses") as? Bool ?? false
        vocabulary = Vocabulary(terms: defaults.stringArray(forKey: "customVocabulary") ?? [])
        muteAudioWhileRecording = defaults.object(forKey: "muteAudioWhileRecording") as? Bool ?? true
        showOverlayIndicator = defaults.object(forKey: "showOverlayIndicator") as? Bool ?? true
        proxyEnabled = defaults.bool(forKey: "proxyEnabled")
        proxyHost = defaults.string(forKey: "proxyHost") ?? "127.0.0.1"
        proxyPort = defaults.string(forKey: "proxyPort") ?? "1087"
        proxyType = defaults.string(forKey: "proxyType").flatMap(ProxyType.init(rawValue:)) ?? .http
    }

    /// The saved model, or the default for `language` when none is saved or the saved one is no longer offered.
    private static func savedModel(in defaults: UserDefaults, language: String) -> String {
        guard let saved = defaults.string(forKey: "selectedModel"),
              ModelOption.isOffered(saved) else {
            return ModelOption.defaultID(language: language)
        }
        return saved
    }
}
