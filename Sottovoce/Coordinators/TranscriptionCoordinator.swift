import Foundation
import SwiftUI
import os.log

private let logger = Logger(subsystem: "com.exsnake.sottovoce", category: "Coordinator")

/// Orchestrates the hotkey → record → transcribe → inject workflow
@MainActor
final class TranscriptionCoordinator: ObservableObject {
    private weak var appState: AppState?
    private var audioService: (any AudioRecording)?
    private var transcriptionService: (any Transcribing)?
    private var textInjectionService: (any TextInjecting)?
    private var audioMuteService: (any SystemAudioMuting)?
    
    /// Work requested while a recording was still starting, carried out once it has started.
    private enum PendingAction {
        case stop
        case cancel
    }
    
    private var isStarting = false
    private var isStopping = false
    private var pendingAction: PendingAction?
    /// Bumped by every new recording and every cancel, so async work can tell it is stale.
    private var session = 0
    private var transcriptionTask: Task<Void, Never>?
    private var errorResetTask: Task<Void, Never>?
    
    func configure(
        appState: AppState,
        audioService: any AudioRecording,
        transcriptionService: any Transcribing,
        textInjectionService: any TextInjecting,
        audioMuteService: any SystemAudioMuting
    ) {
        self.appState = appState
        self.audioService = audioService
        self.transcriptionService = transcriptionService
        self.textInjectionService = textInjectionService
        self.audioMuteService = audioMuteService
    }
    
    /// Start recording when idle; ignored while recording or transcribing
    func startRecordingIfIdle() async {
        guard let appState = appState else { return }
        
        switch appState.transcriptionState {
        case .idle, .error:
            await startRecording()
        case .recording, .transcribing:
            logger.info("Already recording or transcribing, ignoring start")
        }
    }
    
    /// Start recording when idle, stop and transcribe when recording; ignored while transcribing
    func toggleRecording() async {
        guard let appState = appState else { return }
        
        switch appState.transcriptionState {
        case .idle, .error:
            await startRecording()
        case .recording:
            await stopRecordingAndTranscribe()
        case .transcribing:
            logger.info("Transcription in progress, ignoring toggle")
        }
    }
    
    /// Cancel the current recording or transcription. The audio is discarded and nothing is typed.
    func cancel() async {
        guard let appState = appState,
              let audioService = audioService else { return }
        
        if isStarting {
            pendingAction = .cancel
            return
        }
        
        switch appState.transcriptionState {
        case .recording:
            session += 1
            appState.transcriptionState = .idle
            appState.errorMessage = nil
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
            appState.transcriptionState = .idle
            appState.errorMessage = nil
            logger.info("Transcription cancelled")
        
        case .idle, .error:
            break
        }
    }
    
    private func startRecording() async {
        guard let appState = appState,
              let audioService = audioService else {
            logger.error("appState or audioService is nil")
            return
        }
        
        guard !isStarting, !isStopping else {
            logger.info("Start ignored, a recording is starting or stopping")
            return
        }
        isStarting = true
        pendingAction = nil
        errorResetTask?.cancel()
        
        // Check if model is loaded
        let modelLoaded = await transcriptionService?.isModelLoaded == true
        logger.info("Model loaded: \(modelLoaded)")
        
        guard modelLoaded else {
            finishStarting()
            appState.errorMessage = "Model not loaded yet. Please wait..."
            showError("Model not loaded")
            logger.warning("Model not loaded, aborting")
            return
        }
        
        // Check permissions
        logger.info("Mic: \(appState.permissionsService.microphoneGranted), Accessibility: \(appState.permissionsService.accessibilityGranted)")
        guard appState.permissionsService.allPermissionsGranted else {
            finishStarting()
            appState.errorMessage = "Please grant microphone and accessibility permissions"
            showError("Permissions needed")
            return
        }
        
        session += 1
        appState.transcriptionState = .recording
        appState.errorMessage = nil
        
        do {
            // Mute system audio if enabled (so mic doesn't pick up speaker audio)
            if appState.muteAudioWhileRecording, let audioMuteService = audioMuteService {
                do {
                    try await audioMuteService.muteSystemAudio()
                } catch {
                    // Log but don't fail - muting is optional
                    print("[Coordinator] Failed to mute system audio: \(error)")
                }
            }
            
            try await audioService.startRecording()
            print("[Coordinator] Recording started")
        } catch {
            await restoreSystemAudio()
            finishStarting()
            appState.errorMessage = error.localizedDescription
            showError(error.localizedDescription)
            print("[Coordinator] Failed to start recording: \(error)")
            return
        }
        
        switch finishStarting() {
        case .stop:
            await stopRecordingAndTranscribe()
        case .cancel:
            await cancel()
        case nil:
            break
        }
    }
    
    /// Leave the starting phase and hand back whatever was requested meanwhile
    @discardableResult
    private func finishStarting() -> PendingAction? {
        isStarting = false
        let action = pendingAction
        pendingAction = nil
        return action
    }
    
    /// Stop the current recording and transcribe it; ignored when not recording
    func stopRecordingAndTranscribe() async {
        guard let appState = appState,
              let audioService = audioService else {
            logger.error("Missing dependencies in stopRecordingAndTranscribe")
            return
        }
        
        if isStarting {
            if pendingAction != .cancel {
                pendingAction = .stop
            }
            return
        }
        
        logger.info("Current state: \(String(describing: appState.transcriptionState))")
        guard appState.transcriptionState == .recording, !isStopping else {
            logger.warning("Not in recording state, skipping")
            return
        }
        
        let currentSession = session
        isStopping = true
        let audioData = await audioService.stopRecording()
        await restoreSystemAudio()
        isStopping = false
        
        guard currentSession == session else {
            logger.info("Recording was cancelled while stopping")
            return
        }
        logger.info("Recording stopped, duration: \(String(format: "%.2f", audioData.duration))s, samples: \(audioData.samples.count)")
        
        // Check if too short
        guard !audioData.isTooShort else {
            appState.transcriptionState = .idle
            appState.errorMessage = "Recording too short"
            return
        }
        
        appState.transcriptionState = .transcribing
        
        let task = Task { await self.transcribeAndInject(audioData, session: currentSession) }
        transcriptionTask = task
        await task.value
        if currentSession == session {
            transcriptionTask = nil
        }
    }
    
    private func transcribeAndInject(_ audioData: AudioData, session expectedSession: Int) async {
        guard let appState = appState,
              let transcriptionService = transcriptionService,
              let textInjectionService = textInjectionService else { return }
        
        do {
            let text = try await transcriptionService.transcribe(
                audioData,
                language: appState.language,
                prompt: appState.vocabularyPrompt
            )
            
            guard isCurrent(expectedSession) else {
                logger.info("Transcription finished after cancel, discarding result")
                return
            }
            
            logger.info("Transcription result: \(text)")
            appState.lastTranscription = text
            
            // Inject text
            if !text.isEmpty {
                try await textInjectionService.injectText(
                    text,
                    useClipboardFallback: appState.useClipboardFallback,
                    useSimulateKeypresses: appState.useSimulateKeypresses
                )
            }
            
            guard isCurrent(expectedSession) else { return }
            appState.transcriptionState = .idle
            appState.errorMessage = nil
        
        } catch {
            guard isCurrent(expectedSession) else { return }
            appState.errorMessage = error.localizedDescription
            showError(error.localizedDescription)
            logger.error("Transcription failed: \(error.localizedDescription)")
        }
    }
    
    private func isCurrent(_ expectedSession: Int) -> Bool {
        expectedSession == session && !Task.isCancelled
    }
    
    /// Show an error state that falls back to idle on its own
    private func showError(_ message: String) {
        guard let appState = appState else { return }
        appState.transcriptionState = .error(message)
        
        errorResetTask?.cancel()
        errorResetTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled,
                  let appState = self?.appState,
                  case .error = appState.transcriptionState else { return }
            appState.transcriptionState = .idle
        }
    }
    
    /// Restore system audio if we muted it
    private func restoreSystemAudio() async {
        guard let appState = appState,
              appState.muteAudioWhileRecording,
              let audioMuteService = audioMuteService else { return }
        do {
            try await audioMuteService.restoreSystemAudio()
        } catch {
            print("[Coordinator] Failed to restore system audio: \(error)")
        }
    }
}
