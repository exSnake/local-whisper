import Foundation

/// State rendered by the on-screen indicator, and the actions it can trigger.
/// `OverlayController` keeps it in sync with the app and supplies the actions.
@MainActor
final class OverlayModel: ObservableObject {
    @Published var edge: OverlayEdge = .bottom
    @Published var state: TranscriptionState = .idle
    @Published var isHovering = false
    @Published var shortcut: [Keycap] = []
    /// When the current recording started; nil when not recording.
    @Published var recordingStartedAt: Date?
    /// Recent microphone levels in 0...1, oldest first, one per level bar.
    @Published private(set) var levels = Array(repeating: Float(0), count: OverlayMetrics.barCount)
    
    /// Called on every pointer movement while the pill body is pressed.
    var onPress: (() -> Void)?
    /// Called when the pill body is released.
    var onRelease: (() -> Void)?
    /// Called when the pill is activated without the pointer, for example through accessibility.
    var onActivate: (() -> Void)?
    /// Called when the close button is clicked.
    var onCancel: (() -> Void)?
    
    /// Append the newest microphone level, dropping the oldest.
    func pushLevel(_ level: Float) {
        levels.removeFirst()
        levels.append(level)
    }
    
    /// Clear the level history.
    func resetLevels() {
        levels = Array(repeating: 0, count: OverlayMetrics.barCount)
    }
}
