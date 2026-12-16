import Foundation
import os.log

private let logger = Logger(subsystem: "com.exsnake.sottovoce", category: "Coordinator")

/// Runs dictation from start to delivery: checks, mute, recording, transcription and typing.
/// It publishes every outcome on `dictation` and keeps the work that outlives a single call:
/// the pending request of a start in progress, the transcription task and the error reset.
@MainActor
final class TranscriptionCoordinator: DictationCommands {
    private let dictation: DictationSession
    private var preferences: Preferences?
    private var permissionsService: PermissionsService?
    private var audioService: (any AudioRecording)?
    private var transcriptionEngine: (any TranscriptionEngine)?
    private var textInjectionService: (any TextInjecting)?
    private var audioMuteService: (any SystemAudioMuting)?
    
    private var isStarting = false
    private var isStopping = false
    private var pendingAction: PendingAction?
    /// Bumped by every new recording and every cancel, so async work can tell it is stale.
    private var session = 0
    private var transcriptionTask: Task<Void, Never>?
    private var errorResetTask: Task<Void, Never>?
    
    init(dictation: DictationSession) {
        self.dictation = dictation
    }
    
    func configure(
        preferences: Preferences,
        permissionsService: PermissionsService,
        audioService: any AudioRecording,
        transcriptionEngine: any TranscriptionEngine,
        textInjectionService: any TextInjecting,
        audioMuteService: any SystemAudioMuting
    ) {
        self.preferences = preferences
        self.permissionsService = permissionsService
        self.audioService = audioService
        self.transcriptionEngine = transcriptionEngine
        self.textInjectionService = textInjectionService
        self.audioMuteService = audioMuteService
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
        guard let audioService = audioService else { return }
        
        if isStarting {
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
        guard let preferences, let permissionsService,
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
        
        let modelLoaded = await transcriptionEngine?.isModelLoaded == true
        logger.info("Model loaded: \(modelLoaded)")
        
        guard modelLoaded else {
            finishStarting()
            dictation.errorMessage = "Model not loaded yet. Please wait..."
            showError("Model not loaded")
            logger.warning("Model not loaded, aborting")
            return
        }
        
        logger.info("Mic: \(permissionsService.microphoneGranted), Accessibility: \(permissionsService.accessibilityGranted)")
        guard permissionsService.allPermissionsGranted else {
            finishStarting()
            dictation.errorMessage = "Please grant microphone and accessibility permissions"
            showError("Permissions needed")
            return
        }
        
        session += 1
        dictation.state = .recording
        dictation.errorMessage = nil
        
        do {
            // Keeps speaker output out of the recording.
            if preferences.muteAudioWhileRecording, let audioMuteService = audioMuteService {
                do {
                    try await audioMuteService.muteSystemAudio()
                } catch {
                    print("[Coordinator] Failed to mute system audio: \(error)")
                }
            }
            
            try await audioService.startRecording()
            print("[Coordinator] Recording started")
        } catch {
            await restoreSystemAudio()
            finishStarting()
            dictation.errorMessage = error.localizedDescription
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
    
    func stopRecordingAndTranscribe() async {
        guard let audioService = audioService else {
            logger.error("Missing dependencies in stopRecordingAndTranscribe")
            return
        }
        
        if isStarting {
            if pendingAction != .cancel {
                pendingAction = .stop
            }
            return
        }
        
        logger.info("Current state: \(String(describing: self.dictation.state))")
        guard dictation.state == .recording, !isStopping else {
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
        
        guard !audioData.isTooShort else {
            dictation.state = .idle
            dictation.errorMessage = "Recording too short"
            return
        }
        
        dictation.state = .transcribing
        
        let task = Task { await self.transcribeAndInject(audioData, session: currentSession) }
        transcriptionTask = task
        await task.value
        if currentSession == session {
            transcriptionTask = nil
        }
    }
    
    private func transcribeAndInject(_ audioData: AudioData, session expectedSession: Int) async {
        guard let preferences,
              let transcriptionEngine = transcriptionEngine,
              let textInjectionService = textInjectionService else { return }
        
        do {
            let text = try await transcriptionEngine.transcribe(TranscriptionRequest(
                audio: audioData,
                language: preferences.language,
                vocabulary: preferences.vocabulary
            ))
            
            guard isCurrent(expectedSession) else {
                logger.info("Transcription finished after cancel, discarding result")
                return
            }
            
            logger.info("Transcription result: \(text)")
            dictation.lastTranscription = text
            
            if !text.isEmpty {
                try await textInjectionService.injectText(
                    text,
                    useSimulateKeypresses: preferences.useSimulateKeypresses
                )
            }
            
            guard isCurrent(expectedSession) else { return }
            dictation.state = .idle
            dictation.errorMessage = nil
        
        } catch {
            guard isCurrent(expectedSession) else { return }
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
        errorResetTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled,
                  let dictation = self?.dictation,
                  case .error = dictation.state else { return }
            dictation.state = .idle
        }
    }
    
    /// Restore system audio if we muted it
    private func restoreSystemAudio() async {
        guard let preferences,
              preferences.muteAudioWhileRecording,
              let audioMuteService = audioMuteService else { return }
        do {
            try await audioMuteService.restoreSystemAudio()
        } catch {
            print("[Coordinator] Failed to restore system audio: \(error)")
        }
    }
}
