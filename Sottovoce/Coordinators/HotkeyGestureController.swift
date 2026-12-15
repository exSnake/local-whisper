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
    /// Action sequences from `perform` that contain a start and are still running on the coordinator.
    private var startsInFlight = 0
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
    /// `modifierOnly` tells whether the shortcut is made only of modifiers.
    func hotkeyPressed(modifierOnly: Bool) {
        guard appState.transcriptionState != .transcribing else { return }
        perform(gesture.press(at: now(), modifierOnly: modifierOnly))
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
        // A publication between a fresh press and its release must not reset or latch that hold.
        guard startsInFlight == 0 else { return }
        if state == .recording {
            gesture.adoptRunningRecording()
        } else {
            gesture.reset()
        }
        scheduleDeadline()
    }
    
    private func perform(_ action: HotkeyGesture.Action?) {
        perform(action.map { [$0] } ?? [])
    }
    
    /// Carry out `actions` one after the other, each waiting for the previous one to finish.
    private func perform(_ actions: [HotkeyGesture.Action]) {
        scheduleDeadline()
        guard !actions.isEmpty else { return }
        
        let coordinator = appState.coordinator
        let startsRecording = actions.contains(.start)
        if startsRecording {
            startsInFlight += 1
        }
        Task {
            for action in actions {
                switch action {
                case .start:
                    await coordinator.startRecordingIfIdle()
                case .stopAndTranscribe:
                    await coordinator.stopRecordingAndTranscribe()
                case .cancel:
                    await coordinator.cancel()
                }
            }
            if startsRecording {
                startFinished()
            }
        }
    }
    
    /// Bring the gesture in line with the state reached once the last start has finished,
    /// which also forgets a double-tap whose start failed.
    private func startFinished() {
        startsInFlight -= 1
        if startsInFlight == 0 {
            transcriptionStateChanged(to: appState.transcriptionState)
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
