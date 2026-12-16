import Foundation
@testable import Sottovoce

/// An `AppState` in an isolated defaults domain whose coordinator runs on fakes,
/// with both permissions granted.
@MainActor
final class DictationHarness {
    let store = IsolatedDefaults()
    let log = CallLog()
    let appState: AppState
    let recorder: FakeAudioRecorder
    let transcriber: FakeTranscriptionEngine
    let injector: FakeTextInjector
    let muter: FakeAudioMuter

    var coordinator: TranscriptionCoordinator { appState.coordinator }
    var session: DictationSession { appState.session }
    var state: TranscriptionState { session.state }

    init() {
        appState = AppState(defaults: store.defaults, environment: EnvironmentSpy())
        recorder = FakeAudioRecorder(log: log)
        transcriber = FakeTranscriptionEngine(log: log)
        injector = FakeTextInjector(log: log)
        muter = FakeAudioMuter(log: log)
        appState.permissionsService.microphoneGranted = true
        appState.permissionsService.accessibilityGranted = true
        appState.coordinator.configure(
            preferences: appState.preferences,
            permissionsService: appState.permissionsService,
            audioService: recorder,
            transcriptionEngine: transcriber,
            textInjectionService: injector,
            audioMuteService: muter
        )
    }

    func calls() async -> [String] {
        await log.entries
    }

    /// Waits until `condition` holds, failing the wait after `timeout` seconds.
    @discardableResult
    func eventually(timeout: Double = 2, _ condition: () async -> Bool) async -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if await condition() {
                return true
            }
            try? await Task.sleep(for: .milliseconds(5))
        }
        return await condition()
    }
}
