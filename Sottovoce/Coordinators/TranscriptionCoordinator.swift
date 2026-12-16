import Foundation
import os.log

private let logger = Logger(subsystem: "com.exsnake.sottovoce", category: "Coordinator")

/// Runs dictation from start to delivery: checks, mute, recording, transcription and typing.
/// It publishes every outcome on `dictation` and keeps the work that outlives a single call:
/// the pending request of a start in progress, the transcription task and the error reset.
@MainActor
final class TranscriptionCoordinator: DictationCommands {
    private let dictation: DictationSession
    private let settings: DictationSettings
    private let permissions: () -> (microphone: Bool, accessibility: Bool)
    private let audioService: any AudioRecording
    private let transcriptionEngine: any TranscriptionEngine
    private let textInjectionService: any TextInjecting
    private let audioMuteService: any SystemAudioMuting
    private let destinationProbe: any DestinationProbe
    private let accessibilityName: AccessibilityPermissionName
    private let sleep: (Duration) async throws -> Void
    
    private var isStopping = false
    private var pendingAction: PendingAction?
    /// Bumped by every new recording and every cancel, so async work can tell it is stale.
    private var session = 0
    private var transcriptionTask: Task<Void, Never>?
    private var errorResetTask: Task<Void, Never>?
    
    /// `permissions` reports whether the microphone and Accessibility permissions are granted, and
    /// `destinationProbe` reads where text would land, once when a recording stops and again during delivery,
    /// `accessibilityName` names the Accessibility permission in errors as System Settings does, and
    /// `sleep` waits before an error state returns to idle.
    init(
        dictation: DictationSession,
        settings: DictationSettings,
        permissions: @escaping () -> (microphone: Bool, accessibility: Bool),
        audioService: any AudioRecording,
        transcriptionEngine: any TranscriptionEngine,
        textInjectionService: any TextInjecting,
        audioMuteService: any SystemAudioMuting,
        destinationProbe: any DestinationProbe,
        accessibilityName: AccessibilityPermissionName,
        sleep: @escaping (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
    ) {
        self.dictation = dictation
        self.settings = settings
        self.permissions = permissions
        self.audioService = audioService
        self.transcriptionEngine = transcriptionEngine
        self.textInjectionService = textInjectionService
        self.audioMuteService = audioMuteService
        self.destinationProbe = destinationProbe
        self.accessibilityName = accessibilityName
        self.sleep = sleep
    }
    
    func startRecordingIfIdle() async {
        switch dictation.state {
        case .idle, .error:
            await startRecording()
        case .recording, .transcribing:
            logger.info("Already recording or transcribing, ignoring start")
        }
    }
    
    func toggleRecording() async {
        switch dictation.state {
        case .idle, .error:
            await startRecording()
        case .recording:
            await stopRecordingAndTranscribe()
        case .transcribing:
            logger.info("Transcription in progress, ignoring toggle")
        }
    }
    
    func cancel() async {
        if dictation.isStarting {
            pendingAction = .cancel
            return
        }
        
        switch dictation.state {
        case .recording:
            session += 1
            dictation.state = .idle
            dictation.errorMessage = nil
            guard !isStopping else { return }
            
            isStopping = true
            _ = await audioService.stopRecording()
            await restoreSystemAudio()
            isStopping = false
            logger.info("Recording cancelled")
        
        case .transcribing:
            session += 1
            transcriptionTask?.cancel()
            transcriptionTask = nil
            dictation.state = .idle
            dictation.errorMessage = nil
            logger.info("Transcription cancelled")
        
        case .idle, .error:
            break
        }
    }
    
    private func startRecording() async {
        guard !dictation.isStarting, !isStopping else {
            logger.info("Start ignored, a recording is starting or stopping")
            return
        }
        dictation.isStarting = true
        pendingAction = nil
        errorResetTask?.cancel()
        
        let modelLoaded = await transcriptionEngine.isModelLoaded
        logger.info("Model loaded: \(modelLoaded)")
        
        guard modelLoaded else {
            finishStarting()
            dictation.errorMessage = "Model not loaded yet. Please wait..."
            showError("Model not loaded")
            logger.warning("Model not loaded, aborting")
            return
        }
        
        let granted = permissions()
        logger.info("Mic: \(granted.microphone), Accessibility: \(granted.accessibility)")
        guard granted.microphone && granted.accessibility else {
            finishStarting()
            dictation.errorMessage = "Please grant the Microphone and \(accessibilityName.title) permissions"
            showError("Permissions needed")
            return
        }
        
        session += 1
        dictation.state = .recording
        dictation.errorMessage = nil
        dictation.deliveryFailure = nil
        
        do {
            // Keeps speaker output out of the recording.
            if settings.mutesOutputWhileRecording() {
                do {
                    try await audioMuteService.muteSystemAudio()
                } catch {
                    print("[TranscriptionCoordinator] Failed to mute system audio: \(error)")
                }
            }
            
            try await audioService.startRecording()
            print("[TranscriptionCoordinator] Recording started")
        } catch {
            await restoreSystemAudio()
            finishStarting()
            dictation.errorMessage = error.localizedDescription
            showError(error.localizedDescription)
            print("[TranscriptionCoordinator] Failed to start recording: \(error)")
            return
        }
        
        switch finishStarting() {
        case .stop(let destination):
            await stopRecordingAndTranscribe(deliveringTo: destination)
        case .cancel:
            await cancel()
        case nil:
            break
        }
    }
    
    /// Leave the starting phase and hand back whatever was requested meanwhile
    @discardableResult
    private func finishStarting() -> PendingAction? {
        dictation.isStarting = false
        let action = pendingAction
        pendingAction = nil
        return action
    }
    
    func stopRecordingAndTranscribe() async {
        if dictation.isStarting {
            if pendingAction == nil {
                pendingAction = .stop(CapturedDestination(probe: destinationProbe))
            }
            return
        }
        await stopRecordingAndTranscribe(deliveringTo: nil)
    }

    /// Stops and delivers to `requestedDestination`, or to the destination read now when it is nil.
    private func stopRecordingAndTranscribe(deliveringTo requestedDestination: CapturedDestination?) async {
        logger.info("Current state: \(String(describing: self.dictation.state))")
        guard dictation.state == .recording, !isStopping else {
            logger.warning("Not in recording state, skipping")
            return
        }

        let currentSession = session
        let destination = requestedDestination ?? CapturedDestination(probe: destinationProbe)
        isStopping = true
        let audioData = await audioService.stopRecording()
        await restoreSystemAudio()
        isStopping = false
        
        guard currentSession == session else {
            logger.info("Recording was cancelled while stopping")
            return
        }
        logger.info("Recording stopped, duration: \(String(format: "%.2f", audioData.duration))s, samples: \(audioData.samples.count)")
        
        guard !audioData.isTooShort else {
            let message = "Too short to transcribe"
            dictation.errorMessage = message
            showError(message)
            return
        }
        
        dictation.state = .transcribing
        
        let task = Task { await self.transcribeAndInject(audioData, session: currentSession, destination: destination) }
        transcriptionTask = task
        await task.value
        if currentSession == session {
            transcriptionTask = nil
        }
    }
    
    private func transcribeAndInject(
        _ audioData: AudioData,
        session expectedSession: Int,
        destination: CapturedDestination
    ) async {
        do {
            let text = try await transcriptionEngine.transcribe(TranscriptionRequest(
                audio: audioData,
                language: settings.language(),
                vocabulary: settings.vocabulary()
            ))
            
            guard isCurrent(expectedSession) else {
                logger.info("Transcription finished after cancel, discarding result")
                return
            }
            
            logger.info("Transcription result: \(text.count) characters")
            dictation.lastTranscription = text
            
            if !text.isEmpty {
                try await textInjectionService.injectText(
                    text,
                    useSimulateKeypresses: settings.simulatesKeypresses(),
                    isDestinationUnchanged: { await destination.isUnchanged() }
                )
            }
            
            guard isCurrent(expectedSession) else { return }
            dictation.state = .idle
            dictation.errorMessage = nil
        
        } catch {
            guard isCurrent(expectedSession) else { return }
            dictation.deliveryFailure = error as? DeliveryFailure
            dictation.errorMessage = error.localizedDescription
            showError(error.localizedDescription)
            logger.error("Transcription failed: \(error.localizedDescription)")
        }
    }
    
    private func isCurrent(_ expectedSession: Int) -> Bool {
        expectedSession == session && !Task.isCancelled
    }
    
    /// Show an error state that falls back to idle on its own
    private func showError(_ message: String) {
        dictation.state = .error(message)
        
        errorResetTask?.cancel()
        errorResetTask = Task { [weak self, sleep] in
            try? await sleep(.seconds(3))
            guard !Task.isCancelled,
                  let dictation = self?.dictation,
                  case .error = dictation.state else { return }
            dictation.state = .idle
        }
    }
    
    /// Unmutes the output the mute service muted, whatever the mute preference says now.
    /// The app calls it before it quits; with no mute owned it does nothing.
    func restoreSystemAudio() async {
        do {
            try await audioMuteService.restoreSystemAudio()
        } catch {
            print("[TranscriptionCoordinator] Failed to restore system audio: \(error)")
        }
    }
}
