import Foundation

/// Records the microphone for one dictation at a time.
protocol AudioRecording: Actor {
    /// Start capturing. Throws when capture cannot start.
    func startRecording() async throws
    /// Stop capturing and hand back what was recorded.
    func stopRecording() async -> AudioData
}
