import Foundation
import Testing
@testable import Sottovoce

@MainActor
struct AppStateTests {
    @Test func defaultsWhenNothingIsSaved() {
        let store = IsolatedDefaults()
        let state = AppState(defaults: store.defaults, environment: EnvironmentSpy())

        #expect(state.selectedModel == "openai_whisper-large-v3-v20240930_turbo_632MB")
        #expect(state.language == "en")
        #expect(state.useClipboardFallback)
        #expect(!state.useSimulateKeypresses)
        #expect(state.customVocabulary.isEmpty)
        #expect(state.muteAudioWhileRecording)
        #expect(state.showOverlayIndicator)
        #expect(!state.proxyEnabled)
        #expect(state.proxyHost == "127.0.0.1")
        #expect(state.proxyPort == "1087")
        #expect(state.proxyType == .http)
        #expect(state.transcriptionState == .idle)
        #expect(!state.isModelLoaded)
    }

    @Test func constructionWritesNothing() {
        let store = IsolatedDefaults()
        _ = AppState(defaults: store.defaults, environment: EnvironmentSpy())
        #expect(store.defaults.persistentDomain(forName: store.name)?.isEmpty ?? true)
    }

    @Test func loadsSavedSettings() {
        let store = IsolatedDefaults()
        let defaults = store.defaults
        defaults.set("openai_whisper-small_216MB", forKey: "selectedModel")
        defaults.set("it", forKey: "language")
        defaults.set(false, forKey: "useClipboardFallback")
        defaults.set(true, forKey: "useSimulateKeypresses")
        defaults.set(["Sottovoce"], forKey: "customVocabulary")
        defaults.set(false, forKey: "muteAudioWhileRecording")
        defaults.set(false, forKey: "showOverlayIndicator")
        defaults.set("proxy.local", forKey: "proxyHost")
        defaults.set("3128", forKey: "proxyPort")
        defaults.set("SOCKS5", forKey: "proxyType")

        let state = AppState(defaults: defaults, environment: EnvironmentSpy())

        #expect(state.selectedModel == "openai_whisper-small_216MB")
        #expect(state.language == "it")
        #expect(!state.useClipboardFallback)
        #expect(state.useSimulateKeypresses)
        #expect(state.customVocabulary == ["Sottovoce"])
        #expect(!state.muteAudioWhileRecording)
        #expect(!state.showOverlayIndicator)
        #expect(state.proxyHost == "proxy.local")
        #expect(state.proxyPort == "3128")
        #expect(state.proxyType == .socks5)
    }

    @Test func emptyLanguageMeansAutoDetectAndIsKept() {
        let store = IsolatedDefaults()
        store.defaults.set("", forKey: "language")
        #expect(AppState(defaults: store.defaults, environment: EnvironmentSpy()).language == "")
    }

    @Test func unknownProxyTypeFallsBackToHttp() {
        let store = IsolatedDefaults()
        store.defaults.set("FTP", forKey: "proxyType")
        #expect(AppState(defaults: store.defaults, environment: EnvironmentSpy()).proxyType == .http)
    }

    @Test func savedModelNoLongerOfferedFallsBackToTheDefaultWithoutRewritingIt() {
        let store = IsolatedDefaults()
        store.defaults.set("openai_whisper-base", forKey: "selectedModel")

        let state = AppState(defaults: store.defaults, environment: EnvironmentSpy())

        #expect(state.selectedModel == TranscriptionService.defaultModel)
        #expect(store.defaults.string(forKey: "selectedModel") == "openai_whisper-base")
    }

    @Test func changesArePersisted() {
        let store = IsolatedDefaults()
        let state = AppState(defaults: store.defaults, environment: EnvironmentSpy())

        state.selectedModel = "openai_whisper-medium"
        state.language = ""
        state.useClipboardFallback = false
        state.useSimulateKeypresses = true
        state.customVocabulary = ["Kubernetes", "Sottovoce"]
        state.muteAudioWhileRecording = false
        state.showOverlayIndicator = false

        let reloaded = AppState(defaults: store.defaults, environment: EnvironmentSpy())
        #expect(reloaded.selectedModel == "openai_whisper-medium")
        #expect(reloaded.language == "")
        #expect(!reloaded.useClipboardFallback)
        #expect(reloaded.useSimulateKeypresses)
        #expect(reloaded.customVocabulary == ["Kubernetes", "Sottovoce"])
        #expect(!reloaded.muteAudioWhileRecording)
        #expect(!reloaded.showOverlayIndicator)
    }

    @Test func enabledProxyIsPersistedAndAppliedAtStartup() {
        let store = IsolatedDefaults()
        let state = AppState(defaults: store.defaults, environment: EnvironmentSpy())
        state.proxyHost = "proxy.test"
        state.proxyPort = "8080"
        state.proxyType = .socks5
        state.proxyEnabled = true

        let environment = EnvironmentSpy()
        let reloaded = AppState(defaults: store.defaults, environment: environment)

        #expect(reloaded.proxyEnabled)
        #expect(reloaded.proxyHost == "proxy.test")
        #expect(reloaded.proxyPort == "8080")
        #expect(reloaded.proxyType == .socks5)
        #expect(environment.variables == ["ALL_PROXY": "socks5://proxy.test:8080", "all_proxy": "socks5://proxy.test:8080"])
    }

    @Test func disabledProxyIsPersistedAndClearedAtStartup() {
        let store = IsolatedDefaults()
        let state = AppState(defaults: store.defaults, environment: EnvironmentSpy())
        state.proxyEnabled = true
        state.proxyType = .https
        state.proxyEnabled = false

        let environment = EnvironmentSpy(["HTTP_PROXY": "inherited", "all_proxy": "inherited", "NO_PROXY": "localhost"])
        let reloaded = AppState(defaults: store.defaults, environment: environment)

        #expect(!reloaded.proxyEnabled)
        #expect(reloaded.proxyType == .https)
        #expect(environment.variables == ["NO_PROXY": "localhost"])
    }

    @Test(arguments: [
        (AppState.ProxyType.http, ["HTTP_PROXY", "http_proxy"], "http://proxy.test:8080"),
        (.https, ["HTTPS_PROXY", "https_proxy", "HTTP_PROXY", "http_proxy"], "http://proxy.test:8080"),
        (.socks5, ["ALL_PROXY", "all_proxy"], "socks5://proxy.test:8080"),
    ])
    func eachProxyTypeSetsItsVariables(type: AppState.ProxyType, names: [String], url: String) {
        let store = IsolatedDefaults()
        let environment = EnvironmentSpy()
        let state = AppState(defaults: store.defaults, environment: environment)
        state.proxyHost = "proxy.test"
        state.proxyPort = "8080"
        state.proxyType = type
        state.proxyEnabled = true

        #expect(environment.variables == Dictionary(uniqueKeysWithValues: names.map { ($0, url) }))
    }

    @Test func switchingProxyTypeLeavesThePreviousVariablesUntilDisabled() {
        let store = IsolatedDefaults()
        let environment = EnvironmentSpy()
        let state = AppState(defaults: store.defaults, environment: environment)
        state.proxyHost = "proxy.test"
        state.proxyPort = "8080"
        state.proxyType = .https
        state.proxyEnabled = true

        state.proxyType = .socks5
        #expect(environment.variables == [
            "HTTPS_PROXY": "http://proxy.test:8080",
            "https_proxy": "http://proxy.test:8080",
            "HTTP_PROXY": "http://proxy.test:8080",
            "http_proxy": "http://proxy.test:8080",
            "ALL_PROXY": "socks5://proxy.test:8080",
            "all_proxy": "socks5://proxy.test:8080",
        ])

        state.proxyEnabled = false
        #expect(environment.variables.isEmpty)
    }

    @Test func clearingTheHostOrPortOfAWorkingProxyRemovesItsVariables() {
        let store = IsolatedDefaults()
        let environment = EnvironmentSpy()
        let state = AppState(defaults: store.defaults, environment: environment)
        let working = ["HTTP_PROXY": "http://127.0.0.1:1087", "http_proxy": "http://127.0.0.1:1087"]

        state.proxyEnabled = true
        #expect(environment.variables == working)

        state.proxyHost = ""
        #expect(environment.variables.isEmpty)

        state.proxyHost = "127.0.0.1"
        #expect(environment.variables == working)

        state.proxyPort = ""
        #expect(environment.variables.isEmpty)
    }

    @Test func vocabularyPromptJoinsTheWords() {
        let store = IsolatedDefaults()
        let state = AppState(defaults: store.defaults, environment: EnvironmentSpy())
        #expect(state.vocabularyPrompt == nil)
        state.customVocabulary = ["Sottovoce", "WhisperKit", "Kubernetes"]
        #expect(state.vocabularyPrompt == "Sottovoce, WhisperKit, Kubernetes")
    }

    @Test func permissionsStartUngrantedUntilChecked() {
        let store = IsolatedDefaults()
        let state = AppState(defaults: store.defaults, environment: EnvironmentSpy())
        #expect(!state.permissionsService.microphoneGranted)
        #expect(!state.permissionsService.accessibilityGranted)
        #expect(!state.permissionsService.allPermissionsGranted)
    }
}
