import Foundation

/// Records one dictation at a time from an `AudioInput` in Whisper's format (16 kHz mono Float32)
/// and publishes the microphone level while recording.
/// Each recording reads its chunks, in delivery order, from a stream of its own: `stopRecording()`
/// returns every chunk delivered before the input stopped, and a chunk delivered later is discarded.
actor AudioCaptureService: AudioRecording {
    private let input: any AudioInput
    private let now: @Sendable () -> ContinuousClock.Instant
    private var chunkContinuation: AsyncStream<[Float]>.Continuation?
    private var collection: Task<[Float], Never>?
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
        guard collection == nil else {
            throw AudioCaptureError.alreadyRecording
        }
        levelMeter.reset()
        let (chunks, continuation) = AsyncStream.makeStream(of: [Float].self)
        try input.start { samples in
            continuation.yield(samples)
        }
        chunkContinuation = continuation
        collection = Task { await self.collect(chunks) }
    }

    /// Stops the input and waits until every chunk it delivered before stopping is recorded.
    func stopRecording() async -> AudioData {
        let collection = self.collection
        self.collection = nil
        input.stop()
        chunkContinuation?.finish()
        chunkContinuation = nil
        let samples = await collection?.value ?? []
        levelMeter.reset()
        levelContinuation.yield(0)
        return AudioData(samples: samples)
    }

    private func collect(_ chunks: AsyncStream<[Float]>) async -> [Float] {
        var samples: [Float] = []
        for await chunk in chunks {
            samples.append(contentsOf: chunk)
            if let level = levelMeter.level(of: chunk, at: now()) {
                levelContinuation.yield(level)
            }
        }
        return samples
    }
}
