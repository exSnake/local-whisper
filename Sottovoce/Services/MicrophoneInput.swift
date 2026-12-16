import AVFoundation

/// The default input device through `AVAudioEngine`, delivering one chunk per 4096-frame tap buffer.
/// Conversion runs on the audio thread inside the tap; only `[Float]` reaches `deliver`, which must not block.
final class MicrophoneInput: AudioInput {
    private var engine: AVAudioEngine?

    /// Throws `AudioCaptureError.formatError` when the 16 kHz format cannot be built,
    /// or the engine's error when it fails to start.
    func start(deliver: @escaping @Sendable ([Float]) -> Void) throws {
        let engine = AVAudioEngine()
        let inputNode = engine.inputNode
        let inputFormat = inputNode.outputFormat(forBus: 0)
        guard let converter = AudioConverter(inputFormat: inputFormat) else {
            throw AudioCaptureError.formatError
        }
        inputNode.installTap(onBus: 0, bufferSize: 4096, format: inputFormat) { buffer, _ in
            guard let samples = converter.samples(from: buffer) else { return }
            deliver(samples)
        }
        engine.prepare()
        try engine.start()
        self.engine = engine
    }

    func stop() {
        engine?.inputNode.removeTap(onBus: 0)
        engine?.stop()
        engine = nil
    }
}
