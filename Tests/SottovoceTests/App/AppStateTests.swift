import Foundation
import Testing
@testable import Sottovoce

@MainActor
struct AppStateTests {
    @Test func startsIdleWithNoModelLoaded() {
        let store = IsolatedDefaults()
        let state = AppState(defaults: store.defaults, environment: EnvironmentSpy())

        #expect(state.session.state == .idle)
        #expect(!state.modelController.isModelLoaded)
    }

    @Test func constructionWritesNothing() {
        let store = IsolatedDefaults()
        _ = AppState(defaults: store.defaults, environment: EnvironmentSpy())
        #expect(store.defaults.persistentDomain(forName: store.name)?.isEmpty ?? true)
    }

    @Test func enabledProxyIsPersistedAndAppliedAtStartup() {
        let store = IsolatedDefaults()
        let state = AppState(defaults: store.defaults, environment: EnvironmentSpy())
        state.preferences.proxyHost = "proxy.test"
        state.preferences.proxyPort = "8080"
        state.preferences.proxyType = .socks5
        state.preferences.proxyEnabled = true

        let environment = EnvironmentSpy()
        let reloaded = AppState(defaults: store.defaults, environment: environment)

        #expect(reloaded.preferences.proxyEnabled)
        #expect(reloaded.preferences.proxyHost == "proxy.test")
        #expect(reloaded.preferences.proxyPort == "8080")
        #expect(reloaded.preferences.proxyType == .socks5)
        #expect(environment.variables == ["ALL_PROXY": "socks5://proxy.test:8080", "all_proxy": "socks5://proxy.test:8080"])
    }

    @Test func disabledProxyIsPersistedAndClearedAtStartup() {
        let store = IsolatedDefaults()
        let state = AppState(defaults: store.defaults, environment: EnvironmentSpy())
        state.preferences.proxyEnabled = true
        state.preferences.proxyType = .https
        state.preferences.proxyEnabled = false

        let environment = EnvironmentSpy(["HTTP_PROXY": "inherited", "all_proxy": "inherited", "NO_PROXY": "localhost"])
        let reloaded = AppState(defaults: store.defaults, environment: environment)

        #expect(!reloaded.preferences.proxyEnabled)
        #expect(reloaded.preferences.proxyType == .https)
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
        state.preferences.proxyHost = "proxy.test"
        state.preferences.proxyPort = "8080"
        state.preferences.proxyType = type
        state.preferences.proxyEnabled = true

        #expect(environment.variables == Dictionary(uniqueKeysWithValues: names.map { ($0, url) }))
    }

    @Test func switchingProxyTypeLeavesThePreviousVariablesUntilDisabled() {
        let store = IsolatedDefaults()
        let environment = EnvironmentSpy()
        let state = AppState(defaults: store.defaults, environment: environment)
        state.preferences.proxyHost = "proxy.test"
        state.preferences.proxyPort = "8080"
        state.preferences.proxyType = .https
        state.preferences.proxyEnabled = true

        state.preferences.proxyType = .socks5
        #expect(environment.variables == [
            "HTTPS_PROXY": "http://proxy.test:8080",
            "https_proxy": "http://proxy.test:8080",
            "HTTP_PROXY": "http://proxy.test:8080",
            "http_proxy": "http://proxy.test:8080",
            "ALL_PROXY": "socks5://proxy.test:8080",
            "all_proxy": "socks5://proxy.test:8080",
        ])

        state.preferences.proxyEnabled = false
        #expect(environment.variables.isEmpty)
    }

    @Test func clearingTheHostOrPortOfAWorkingProxyRemovesItsVariables() {
        let store = IsolatedDefaults()
        let environment = EnvironmentSpy()
        let state = AppState(defaults: store.defaults, environment: environment)
        let working = ["HTTP_PROXY": "http://127.0.0.1:1087", "http_proxy": "http://127.0.0.1:1087"]

        state.preferences.proxyEnabled = true
        #expect(environment.variables == working)

        state.preferences.proxyHost = ""
        #expect(environment.variables.isEmpty)

        state.preferences.proxyHost = "127.0.0.1"
        #expect(environment.variables == working)

        state.preferences.proxyPort = ""
        #expect(environment.variables.isEmpty)
    }

    @Test func republishesEveryChangeOfTheDictationSession() {
        let store = IsolatedDefaults()
        let state = AppState(defaults: store.defaults, environment: EnvironmentSpy())
        let recorder = EventRecorder()
        let subscription = state.objectWillChange.sink { recorder.record("change") }

        state.session.state = .recording
        state.session.errorMessage = "detail"
        state.session.lastTranscription = "text"

        #expect(recorder.events == ["change", "change", "change"])
        subscription.cancel()
    }

    @Test func coordinatorPublishesOnTheSessionOfTheGraph() async {
        let store = IsolatedDefaults()
        let state = AppState(defaults: store.defaults, environment: EnvironmentSpy())

        await state.coordinator.startRecordingIfIdle()

        #expect(state.session.state == .error("Model not loaded"))
        #expect(state.session.errorMessage == "Model not loaded yet. Please wait...")
    }

    @Test func proxyIsAppliedAtCreationBeforeAnyEdit() {
        let store = IsolatedDefaults()
        store.defaults.set(true, forKey: "proxyEnabled")
        let environment = EnvironmentSpy()

        _ = AppState(defaults: store.defaults, environment: environment)

        #expect(environment.variables == ["HTTP_PROXY": "http://127.0.0.1:1087", "http_proxy": "http://127.0.0.1:1087"])
    }

    @Test func permissionsStartUngrantedUntilChecked() {
        let store = IsolatedDefaults()
        let state = AppState(defaults: store.defaults, environment: EnvironmentSpy())
        #expect(!state.permissionsService.microphoneGranted)
        #expect(!state.permissionsService.accessibilityGranted)
        #expect(!state.permissionsService.allPermissionsGranted)
    }
}
