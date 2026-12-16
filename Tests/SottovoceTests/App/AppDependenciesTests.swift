import Carbon.HIToolbox
import Foundation
import Testing
@testable import Sottovoce

@MainActor
struct AppDependenciesTests {
    private let logDirectory = TemporaryDirectory()
    private let console = LineSink()

    @Test func startsIdleWithNoModelLoaded() {
        let store = IsolatedDefaults()
        let dependencies = makeDependencies(store)

        #expect(dependencies.session.state == .idle)
        #expect(!dependencies.modelController.isModelLoaded)
    }

    @Test(arguments: [
        (26, AccessibilityPermissionName.accessibility),
        (27, .deviceControlAndDataAccess),
    ])
    func namesThePermissionAfterTheSystemVersionItIsGiven(_ majorVersion: Int, _ name: AccessibilityPermissionName) {
        let dependencies = makeDependencies(IsolatedDefaults(), systemMajorVersion: majorVersion)

        #expect(dependencies.accessibilityPermissionName == name)
    }

    @Test func withoutAnUpdaterTheGraphOffersNoUpdateControls() {
        let dependencies = makeDependencies(IsolatedDefaults())

        #expect(dependencies.updates.controls == nil)
    }

    @Test func theGivenUpdaterBacksTheUpdateControls() {
        let updater = FakeSoftwareUpdater(canCheckForUpdates: true, automaticallyChecksForUpdates: false)
        let dependencies = makeDependencies(IsolatedDefaults(), updater: updater)

        dependencies.updates.checkNow()

        #expect(dependencies.updates.controls == UpdateControls(canCheck: true, checksAutomatically: false))
        #expect(updater.checks == 1)
    }

    @Test func constructionWritesNothing() {
        let store = IsolatedDefaults()
        _ = makeDependencies(store)
        #expect(store.defaults.persistentDomain(forName: store.name)?.isEmpty ?? true)
    }

    @Test func enabledProxyIsPersistedAndAppliedAtStartup() {
        let store = IsolatedDefaults()
        let dependencies = makeDependencies(store)
        dependencies.preferences.proxyHost = "proxy.test"
        dependencies.preferences.proxyPort = "8080"
        dependencies.preferences.proxyType = .socks5
        dependencies.preferences.proxyEnabled = true

        let environment = EnvironmentSpy()
        let reloaded = makeDependencies(store, environment: environment)

        #expect(reloaded.preferences.proxyEnabled)
        #expect(reloaded.preferences.proxyHost == "proxy.test")
        #expect(reloaded.preferences.proxyPort == "8080")
        #expect(reloaded.preferences.proxyType == .socks5)
        #expect(environment.variables == ["ALL_PROXY": "socks5://proxy.test:8080", "all_proxy": "socks5://proxy.test:8080"])
    }

    @Test func disabledProxyIsPersistedAndClearedAtStartup() {
        let store = IsolatedDefaults()
        let dependencies = makeDependencies(store)
        dependencies.preferences.proxyEnabled = true
        dependencies.preferences.proxyType = .https
        dependencies.preferences.proxyEnabled = false

        let environment = EnvironmentSpy(["HTTP_PROXY": "inherited", "all_proxy": "inherited", "NO_PROXY": "localhost"])
        let reloaded = makeDependencies(store, environment: environment)

        #expect(!reloaded.preferences.proxyEnabled)
        #expect(reloaded.preferences.proxyType == .https)
        #expect(environment.variables == ["NO_PROXY": "localhost"])
    }

    @Test(arguments: [
        (ProxyType.http, ["HTTP_PROXY", "http_proxy"], "http://proxy.test:8080"),
        (.https, ["HTTPS_PROXY", "https_proxy", "HTTP_PROXY", "http_proxy"], "http://proxy.test:8080"),
        (.socks5, ["ALL_PROXY", "all_proxy"], "socks5://proxy.test:8080"),
    ])
    func eachProxyTypeSetsItsVariables(type: ProxyType, names: [String], url: String) {
        let store = IsolatedDefaults()
        let environment = EnvironmentSpy()
        let dependencies = makeDependencies(store, environment: environment)
        dependencies.preferences.proxyHost = "proxy.test"
        dependencies.preferences.proxyPort = "8080"
        dependencies.preferences.proxyType = type
        dependencies.preferences.proxyEnabled = true

        #expect(environment.variables == Dictionary(uniqueKeysWithValues: names.map { ($0, url) }))
    }

    @Test func switchingProxyTypeLeavesThePreviousVariablesUntilDisabled() {
        let store = IsolatedDefaults()
        let environment = EnvironmentSpy()
        let dependencies = makeDependencies(store, environment: environment)
        dependencies.preferences.proxyHost = "proxy.test"
        dependencies.preferences.proxyPort = "8080"
        dependencies.preferences.proxyType = .https
        dependencies.preferences.proxyEnabled = true

        dependencies.preferences.proxyType = .socks5
        #expect(environment.variables == [
            "HTTPS_PROXY": "http://proxy.test:8080",
            "https_proxy": "http://proxy.test:8080",
            "HTTP_PROXY": "http://proxy.test:8080",
            "http_proxy": "http://proxy.test:8080",
            "ALL_PROXY": "socks5://proxy.test:8080",
            "all_proxy": "socks5://proxy.test:8080",
        ])

        dependencies.preferences.proxyEnabled = false
        #expect(environment.variables.isEmpty)
    }

    @Test func clearingTheHostOrPortOfAWorkingProxyRemovesItsVariables() {
        let store = IsolatedDefaults()
        let environment = EnvironmentSpy()
        let dependencies = makeDependencies(store, environment: environment)
        let working = ["HTTP_PROXY": "http://127.0.0.1:1087", "http_proxy": "http://127.0.0.1:1087"]

        dependencies.preferences.proxyEnabled = true
        #expect(environment.variables == working)

        dependencies.preferences.proxyHost = ""
        #expect(environment.variables.isEmpty)

        dependencies.preferences.proxyHost = "127.0.0.1"
        #expect(environment.variables == working)

        dependencies.preferences.proxyPort = ""
        #expect(environment.variables.isEmpty)
    }

    @Test func coordinatorPublishesOnTheSessionOfTheGraph() async {
        let store = IsolatedDefaults()
        let dependencies = makeDependencies(store)

        await dependencies.coordinator.startRecordingIfIdle()

        #expect(dependencies.session.state == .error("Model not loaded"))
        #expect(dependencies.session.errorMessage == "Model not loaded yet. Please wait...")
    }

    @Test func proxyIsAppliedAtCreationBeforeAnyEdit() {
        let store = IsolatedDefaults()
        store.defaults.set(true, forKey: "proxyEnabled")
        let environment = EnvironmentSpy()

        _ = makeDependencies(store, environment: environment)

        #expect(environment.variables == ["HTTP_PROXY": "http://127.0.0.1:1087", "http_proxy": "http://127.0.0.1:1087"])
    }

    @Test func permissionsStartUngrantedUntilChecked() {
        let store = IsolatedDefaults()
        let dependencies = makeDependencies(store)
        #expect(!dependencies.permissionsService.microphoneGranted)
        #expect(!dependencies.permissionsService.accessibilityGranted)
        #expect(!dependencies.permissionsService.allPermissionsGranted)
    }

    @Test func hotkeyManagerReadsAndSavesTheShortcutInTheGivenDefaults() {
        let store = IsolatedDefaults()
        let f5 = Shortcut(keyCode: UInt16(kVK_F5), modifiers: [])
        ShortcutStore(defaults: store.defaults).save(f5)

        let dependencies = makeDependencies(store)
        dependencies.hotkeyManager.loadSavedHotkey()
        #expect(dependencies.hotkeyManager.shortcut == f5)

        dependencies.hotkeyManager.setHotkey(keyCode: nil, modifiers: [.maskAlternate, .maskCommand])
        #expect(ShortcutStore(defaults: store.defaults).load(over: f5) == Shortcut(keyCode: nil, modifiers: [.maskAlternate, .maskCommand]))
    }

    @Test func proxyAddressReachesTheEnvironmentAndNoDiagnostic() throws {
        let secret = "SENTINEL-7f3a"
        let store = IsolatedDefaults()
        let environment = EnvironmentSpy()
        let dependencies = makeDependencies(store, environment: environment)
        dependencies.preferences.proxyHost = secret
        dependencies.preferences.proxyPort = secret
        dependencies.preferences.proxyType = .https
        dependencies.preferences.proxyEnabled = true

        #expect(environment.variables["HTTPS_PROXY"] == "http://\(secret):\(secret)")
        #expect(!console.all.isEmpty)
        #expect(console.all.allSatisfy { !$0.contains(secret) })
        let file = (try? String(contentsOf: logFile, encoding: .utf8)) ?? ""
        #expect(!file.contains(secret))
    }

    private var logFile: URL {
        logDirectory.url.appendingPathComponent("Sottovoce.log")
    }

    private func makeDependencies(
        _ store: IsolatedDefaults,
        environment: EnvironmentSpy = EnvironmentSpy(),
        systemMajorVersion: Int = 26,
        updater: (any SoftwareUpdater)? = nil
    ) -> AppDependencies {
        AppDependencies(
            defaults: store.defaults,
            environment: environment,
            log: DiagnosticLog(fileURL: logFile, console: console.write),
            systemMajorVersion: systemMajorVersion,
            updater: updater
        )
    }
}
