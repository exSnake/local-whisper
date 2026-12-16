import AVFoundation

/// Turns microphone buffers into Whisper's 16 kHz mono Float32 samples.
/// It touches no actor state, so the input tap calls it synchronously on the audio thread;
/// only the returned `[Float]` leaves that thread.
struct AudioConverter {
    private let converter: AVAudioConverter?
    private let outputFormat: AVAudioFormat

    /// Prepares conversion from `inputFormat`, or returns nil when the 16 kHz mono format cannot be built.
    /// Input already at 16 kHz with one channel is copied as it is.
    init?(inputFormat: AVAudioFormat) {
        guard let outputFormat = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: Double(AudioData.sampleRate),
            channels: 1,
            interleaved: false
        ) else {
            return nil
        }
        self.outputFormat = outputFormat
        if inputFormat.sampleRate != outputFormat.sampleRate || inputFormat.channelCount != 1 {
            converter = AVAudioConverter(from: inputFormat, to: outputFormat)
        } else {
            converter = nil
        }
    }

    /// The samples of `buffer` at 16 kHz mono, or nil when they cannot be read or converted.
    func samples(from buffer: AVAudioPCMBuffer) -> [Float]? {
        guard let converter else {
            return firstChannel(of: buffer)
        }
        let frameCapacity = AVAudioFrameCount(
            Double(buffer.frameLength) * outputFormat.sampleRate / buffer.format.sampleRate
        )
        guard let convertedBuffer = AVAudioPCMBuffer(pcmFormat: outputFormat, frameCapacity: frameCapacity) else {
            return nil
        }
        var error: NSError?
        let status = converter.convert(to: convertedBuffer, error: &error) { _, outStatus in
            outStatus.pointee = .haveData
            return buffer
        }
        guard status != .error else { return nil }
        return firstChannel(of: convertedBuffer)
    }

    private func firstChannel(of buffer: AVAudioPCMBuffer) -> [Float]? {
        guard let channelData = buffer.floatChannelData?[0] else { return nil }
        return Array(UnsafeBufferPointer(start: channelData, count: Int(buffer.frameLength)))
    }
}
