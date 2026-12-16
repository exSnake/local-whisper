import Combine
import Foundation

/// Feeds hotkey events to a `HotkeyGesture` and carries out its actions through `commands`.
/// It keeps the gesture in step with recordings started or stopped elsewhere, such as from
/// the on-screen indicator.
@MainActor
final class HotkeyGestureController {
    private let session: DictationSession
    private let commands: any DictationCommands
    private let now: () -> TimeInterval
    private let schedule: (TimeInterval, DispatchWorkItem) -> Void
    private var gesture = HotkeyGesture()
    private var deadlineWork: DispatchWorkItem?
    /// Action sequences from `perform` that contain a start and are still running.
    private var startsInFlight = 0
    private var cancellables = Set<AnyCancellable>()
    
    /// `now` must be monotonic and in seconds. `schedule` runs the work on the main queue after the
    /// given number of seconds.
    init(
        session: DictationSession,
        commands: any DictationCommands,
        now: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime },
        schedule: @escaping (TimeInterval, DispatchWorkItem) -> Void = { delay, work in
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
        }
    ) {
        self.session = session
        self.commands = commands
        self.now = now
        self.schedule = schedule
    }
    
    /// Start following the transcription state.
    func start() {
        session.$state
            .removeDuplicates()
            .sink { [weak self] state in
                self?.transcriptionStateChanged(to: state)
            }
            .store(in: &cancellables)
    }
    
    /// The hotkey went down. Ignored while a transcription is running.
    /// `modifierOnly` tells whether the shortcut is made only of modifiers.
    func hotkeyPressed(modifierOnly: Bool) {
        guard session.state != .transcribing else { return }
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
        
        let commands = self.commands
        let startsRecording = actions.contains(.start)
        if startsRecording {
            startsInFlight += 1
        }
        Task {
            for action in actions {
                switch action {
                case .start:
                    await commands.startRecordingIfIdle()
                case .stopAndTranscribe:
                    await commands.stopRecordingAndTranscribe()
                case .cancel:
                    await commands.cancel()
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
            transcriptionStateChanged(to: session.state)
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
        schedule(max(0, deadline - now()), work)
    }
}
