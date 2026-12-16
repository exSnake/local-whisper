import Foundation
@testable import Sottovoce

/// A coordinator in an isolated defaults domain running on fakes and virtual time,
/// with both permissions granted.
@MainActor
final class DictationHarness {
    let store = IsolatedDefaults()
    let log = CallLog()
    let preferences: Preferences
    let permissionsService = PermissionsService()
    let session = DictationSession()
    let sleeper = ManualSleeper()
    let coordinator: TranscriptionCoordinator
    let recorder: FakeAudioRecorder
    let transcriber: FakeTranscriptionEngine
    let injector: FakeTextInjector
    let muter: FakeAudioMuter
    let destination = FakeDestinationProbe()

    var state: TranscriptionState { session.state }

    init() {
        preferences = Preferences(defaults: store.defaults)
        recorder = FakeAudioRecorder(log: log)
        transcriber = FakeTranscriptionEngine(log: log)
        injector = FakeTextInjector(log: log)
        muter = FakeAudioMuter(log: log)
        permissionsService.microphoneGranted = true
        permissionsService.accessibilityGranted = true
        coordinator = TranscriptionCoordinator(
            dictation: session,
            settings: DictationSettings(preferences: preferences),
            permissions: { [permissionsService] in
                (permissionsService.microphoneGranted, permissionsService.accessibilityGranted)
            },
            audioService: recorder,
            transcriptionEngine: transcriber,
            textInjectionService: injector,
            audioMuteService: muter,
            destinationProbe: destination,
            sleep: { [sleeper] in try await sleeper.sleep(for: $0) }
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
