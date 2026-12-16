import Foundation

/// Silences the speakers while recording so the microphone does not pick them up.
protocol SystemAudioMuting: Actor {
    /// Mute the default output device and remember it, unless it is already muted.
    func muteSystemAudio() async throws
    /// Unmute the device `muteSystemAudio()` muted, whichever device is the default output now.
    /// Does nothing when no mute is owned, so it is safe to call at any time and more than once.
    func restoreSystemAudio() async throws
}
