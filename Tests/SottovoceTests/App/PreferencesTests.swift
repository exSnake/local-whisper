import Foundation
import Testing
@testable import Sottovoce

@MainActor
struct PreferencesTests {
    @Test func defaultsWhenNothingIsSaved() {
        let store = IsolatedDefaults()
        let preferences = Preferences(defaults: store.defaults)

        #expect(preferences.selectedModel == ModelOption.parakeetUltraID)
        #expect(preferences.language == "en")
        #expect(!preferences.useSimulateKeypresses)
        #expect(preferences.vocabulary.terms.isEmpty)
        #expect(preferences.muteAudioWhileRecording)
        #expect(preferences.showOverlayIndicator)
        #expect(!preferences.proxyEnabled)
        #expect(preferences.proxyHost == "127.0.0.1")
        #expect(preferences.proxyPort == "1087")
        #expect(preferences.proxyType == .http)
    }

    @Test func constructionWritesNothing() {
        let store = IsolatedDefaults()
        _ = Preferences(defaults: store.defaults)
        #expect(store.defaults.persistentDomain(forName: store.name)?.isEmpty ?? true)
    }

    @Test func loadsSavedSettings() {
        let store = IsolatedDefaults()
        let defaults = store.defaults
        defaults.set("openai_whisper-small_216MB", forKey: "selectedModel")
        defaults.set("it", forKey: "language")
        defaults.set(true, forKey: "useSimulateKeypresses")
        defaults.set(["Sottovoce"], forKey: "customVocabulary")
        defaults.set(false, forKey: "muteAudioWhileRecording")
        defaults.set(false, forKey: "showOverlayIndicator")
        defaults.set("proxy.local", forKey: "proxyHost")
        defaults.set("3128", forKey: "proxyPort")
        defaults.set("SOCKS5", forKey: "proxyType")

        let preferences = Preferences(defaults: defaults)

        #expect(preferences.selectedModel == "openai_whisper-small_216MB")
        #expect(preferences.language == "it")
        #expect(preferences.useSimulateKeypresses)
        #expect(preferences.vocabulary.terms == ["Sottovoce"])
        #expect(!preferences.muteAudioWhileRecording)
        #expect(!preferences.showOverlayIndicator)
        #expect(preferences.proxyHost == "proxy.local")
        #expect(preferences.proxyPort == "3128")
        #expect(preferences.proxyType == .socks5)
    }

    @Test func emptyLanguageMeansAutoDetectAndIsKept() {
        let store = IsolatedDefaults()
        store.defaults.set("", forKey: "language")
        #expect(Preferences(defaults: store.defaults).language == "")
    }

    @Test func unknownProxyTypeFallsBackToHttp() {
        let store = IsolatedDefaults()
        store.defaults.set("FTP", forKey: "proxyType")
        #expect(Preferences(defaults: store.defaults).proxyType == .http)
    }

    @Test func savedModelNoLongerOfferedFallsBackToTheDefaultWithoutRewritingIt() {
        let store = IsolatedDefaults()
        store.defaults.set("openai_whisper-base", forKey: "selectedModel")

        let preferences = Preferences(defaults: store.defaults)

        #expect(preferences.selectedModel == ModelOption.parakeetUltraID)
        #expect(store.defaults.string(forKey: "selectedModel") == "openai_whisper-base")
    }

    @Test func savedWhisperTurboIsKept() {
        let store = IsolatedDefaults()
        store.defaults.set(ModelOption.whisperTurboID, forKey: "selectedModel")
        #expect(Preferences(defaults: store.defaults).selectedModel == ModelOption.whisperTurboID)
    }

    @Test func withNoSavedModelALanguageParakeetDoesNotCoverStartsOnWhisperTurbo() {
        let store = IsolatedDefaults()
        store.defaults.set("ja", forKey: "language")
        #expect(Preferences(defaults: store.defaults).selectedModel == ModelOption.whisperTurboID)
    }

    @Test func savedParakeetModelIsKept() {
        let store = IsolatedDefaults()
        store.defaults.set(ModelOption.parakeetUltraID, forKey: "selectedModel")

        #expect(Preferences(defaults: store.defaults).selectedModel == ModelOption.parakeetUltraID)
    }

    @Test func changesArePersisted() {
        let store = IsolatedDefaults()
        let preferences = Preferences(defaults: store.defaults)

        preferences.selectedModel = "openai_whisper-medium"
        preferences.language = ""
        preferences.useSimulateKeypresses = true
        preferences.vocabulary = Vocabulary(terms: ["Kubernetes", "Sottovoce"])
        preferences.muteAudioWhileRecording = false
        preferences.showOverlayIndicator = false

        let reloaded = Preferences(defaults: store.defaults)
        #expect(reloaded.selectedModel == "openai_whisper-medium")
        #expect(reloaded.language == "")
        #expect(reloaded.useSimulateKeypresses)
        #expect(reloaded.vocabulary.terms == ["Kubernetes", "Sottovoce"])
        #expect(!reloaded.muteAudioWhileRecording)
        #expect(!reloaded.showOverlayIndicator)
    }

    @Test func vocabularyPromptJoinsTheWords() {
        let store = IsolatedDefaults()
        let preferences = Preferences(defaults: store.defaults)
        #expect(preferences.vocabulary.prompt == nil)
        preferences.vocabulary = Vocabulary(terms: ["Sottovoce", "WhisperKit", "Kubernetes"])
        #expect(preferences.vocabulary.prompt == "Sottovoce, WhisperKit, Kubernetes")
    }

    @Test func proxyEditsArePublishedAfterTheyAreStored() {
        let store = IsolatedDefaults()
        let preferences = Preferences(defaults: store.defaults)
        var published: [(ProxySettings, String?)] = []
        let subscription = preferences.proxyEdits.sink { proxy in
            published.append((proxy, store.defaults.string(forKey: "proxyHost")))
        }

        preferences.proxyHost = "proxy.test"
        preferences.proxyEnabled = true

        #expect(published.map(\.0) == [
            ProxySettings(isEnabled: false, host: "proxy.test", port: "1087", type: .http),
            ProxySettings(isEnabled: true, host: "proxy.test", port: "1087", type: .http),
        ])
        #expect(published.map(\.1) == ["proxy.test", "proxy.test"])
        subscription.cancel()
    }
}
