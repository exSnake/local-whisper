import Combine
import Foundation

/// Feeds hotkey events to a `HotkeyGesture` and carries out its actions on the coordinator.
/// It keeps the gesture in step with recordings started or stopped elsewhere, such as from
/// the on-screen indicator.
@MainActor
final class HotkeyGestureController {
    private let appState: AppState
    private let now: () -> TimeInterval
    private var gesture = HotkeyGesture()
    private var deadlineWork: DispatchWorkItem?
    private var cancellables = Set<AnyCancellable>()
    
    /// `now` must be monotonic and in seconds.
    init(appState: AppState, now: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime }) {
        self.appState = appState
        self.now = now
    }
    
    /// Start following the transcription state.
    func start() {
        appState.$transcriptionState
            .removeDuplicates()
            .sink { [weak self] state in
                self?.transcriptionStateChanged(to: state)
            }
            .store(in: &cancellables)
    }
    
    /// The hotkey went down. Ignored while a transcription is running.
    func hotkeyPressed() {
        guard appState.transcriptionState != .transcribing else { return }
        perform(gesture.press(at: now()))
    }
    
    /// The hotkey went up.
    func hotkeyReleased() {
        perform(gesture.release(at: now()))
    }
    
    /// The held hotkey was the start of another shortcut.
    func hotkeyInterrupted() {
        perform(gesture.interrupt())
    }
    
    private func transcriptionStateChanged(to state: TranscriptionState) {
        if state == .recording {
            gesture.adoptRunningRecording()
        } else {
            gesture.reset()
        }
        scheduleDeadline()
    }
    
    private func perform(_ action: HotkeyGesture.Action?) {
        scheduleDeadline()
        guard let action else { return }
        
        let coordinator = appState.coordinator
        switch action {
        case .start:
            Task { await coordinator.startRecordingIfIdle() }
        case .stopAndTranscribe:
            Task { await coordinator.stopRecordingAndTranscribe() }
        case .cancel:
            Task { await coordinator.cancel() }
        }
    }
    
    private func scheduleDeadline() {
        deadlineWork?.cancel()
        deadlineWork = nil
        guard let deadline = gesture.deadline else { return }
        
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.perform(self.gesture.tick(at: self.now()))
            }
        }
        deadlineWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + max(0, deadline - now()), execute: work)
    }
}
