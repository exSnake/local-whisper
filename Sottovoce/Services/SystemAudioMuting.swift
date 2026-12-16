import Foundation

/// Silences the speakers while recording so the microphone does not pick them up.
protocol SystemAudioMuting: Actor {
    /// Mute the output, remembering whether it was already muted.
    func muteSystemAudio() async throws
    /// Put the output back the way `muteSystemAudio()` found it.
    func restoreSystemAudio() async throws
}
