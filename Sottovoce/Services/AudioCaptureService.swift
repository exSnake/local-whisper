import Foundation

/// Records one dictation at a time from an `AudioInput` in Whisper's format (16 kHz mono Float32)
/// and publishes the microphone level while recording.
/// Each delivered chunk reaches the actor in its own task; chunks arriving while not recording are dropped.
actor AudioCaptureService: AudioRecording {
    private let input: any AudioInput
    private let now: @Sendable () -> ContinuousClock.Instant
    private var audioBuffers: [Float] = []
    private var isCurrentlyRecording = false
    private var levelMeter = LevelMeter()
    private let levelContinuation: AsyncStream<Float>.Continuation

    /// Microphone level while recording, from `LevelMeter`. It keeps only the newest unread value
    /// and receives 0 when recording stops.
    nonisolated let levelStream: AsyncStream<Float>

    /// `input` supplies the audio; `now` timestamps each chunk for the level throttle.
    /// The app passes `MicrophoneInput` and the continuous clock.
    init(input: any AudioInput, now: @escaping @Sendable () -> ContinuousClock.Instant) {
        self.input = input
        self.now = now
        let (stream, continuation) = AsyncStream.makeStream(of: Float.self, bufferingPolicy: .bufferingNewest(1))
        self.levelStream = stream
        self.levelContinuation = continuation
    }

    func startRecording() async throws {
        guard !isCurrentlyRecording else {
            throw AudioCaptureError.alreadyRecording
        }
        audioBuffers.removeAll()
        levelMeter.reset()
        try input.start { [weak self] samples in
            guard let self else { return }
            Task {
                await self.appendSamples(samples)
            }
        }
        isCurrentlyRecording = true
    }

    func stopRecording() async -> AudioData {
        isCurrentlyRecording = false
        input.stop()
        let samples = audioBuffers
        audioBuffers.removeAll()
        levelMeter.reset()
        levelContinuation.yield(0)
        return AudioData(samples: samples)
    }

    private func appendSamples(_ samples: [Float]) {
        guard isCurrentlyRecording else { return }
        audioBuffers.append(contentsOf: samples)
        if let level = levelMeter.level(of: samples, at: now()) {
            levelContinuation.yield(level)
        }
    }
}
