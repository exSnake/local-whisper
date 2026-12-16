import Foundation
import AVFoundation

/// Captures audio from the microphone in Whisper-compatible format (16kHz mono Float32)
actor AudioCaptureService: AudioRecording {
    private var audioEngine: AVAudioEngine?
    private var audioBuffers: [Float] = []
    private var isCurrentlyRecording = false
    
    // Whisper requires 16kHz sample rate
    private let targetSampleRate: Double = 16000
    
    private static let levelFloorDecibels: Float = -55
    private static let levelCeilingDecibels: Float = -15
    private static let levelDecay: Float = 0.7
    private static let levelInterval: Duration = .milliseconds(40)
    
    private let levelContinuation: AsyncStream<Float>.Continuation
    private var smoothedLevel: Float = 0
    private var lastLevelEmission = ContinuousClock.now
    
    /// Microphone level while recording, normalized to 0...1 and smoothed.
    /// Throttled to a rate suited to an on-screen meter; emits 0 when recording stops.
    nonisolated let levelStream: AsyncStream<Float>
    
    init() {
        let (stream, continuation) = AsyncStream.makeStream(of: Float.self, bufferingPolicy: .bufferingNewest(1))
        self.levelStream = stream
        self.levelContinuation = continuation
    }
    
    var isRecording: Bool {
        isCurrentlyRecording
    }
    
    func startRecording() async throws {
        guard !isCurrentlyRecording else {
            throw AudioCaptureError.alreadyRecording
        }
        
        audioBuffers.removeAll()
        smoothedLevel = 0
        lastLevelEmission = .now - Self.levelInterval
        
        let engine = AVAudioEngine()
        let inputNode = engine.inputNode
        let inputFormat = inputNode.outputFormat(forBus: 0)
        
        // Create converter format for 16kHz mono
        guard let converterFormat = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: targetSampleRate,
            channels: 1,
            interleaved: false
        ) else {
            throw AudioCaptureError.formatError
        }
        
        // Create converter if sample rates differ
        let converter: AVAudioConverter?
        if inputFormat.sampleRate != targetSampleRate || inputFormat.channelCount != 1 {
            converter = AVAudioConverter(from: inputFormat, to: converterFormat)
        } else {
            converter = nil
        }
        
        // Install tap on input node
        // All non-Sendable audio processing (buffer, converter) happens
        // synchronously in the tap callback; only Sendable [Float] crosses
        // the actor boundary.
        let localConverter = converter
        inputNode.installTap(onBus: 0, bufferSize: 4096, format: inputFormat) { [weak self] buffer, _ in
            // Extract + convert samples synchronously on the audio thread
            let finalSamples = Self.extractSamples(
                from: buffer,
                converter: localConverter,
                targetSampleRate: 16000,
                outputFormat: converterFormat
            )
            guard let finalSamples else { return }
            guard let self else { return }
            
            Task { [finalSamples] in
                await self.appendSamples(finalSamples)
            }
        }
        
        engine.prepare()
        try engine.start()
        
        self.audioEngine = engine
        isCurrentlyRecording = true
    }
    
    func stopRecording() async -> AudioData {
        isCurrentlyRecording = false
        
        audioEngine?.inputNode.removeTap(onBus: 0)
        audioEngine?.stop()
        audioEngine = nil
        
        let samples = audioBuffers
        audioBuffers.removeAll()
        
        smoothedLevel = 0
        levelContinuation.yield(0)
        
        return AudioData(samples: samples)
    }
    
    /// Synchronously extract and convert float samples from an AVAudioPCMBuffer.
    /// All non-Sendable types stay within this static method; only [Float] crosses actor boundaries.
    private nonisolated static func extractSamples(
        from buffer: AVAudioPCMBuffer,
        converter: AVAudioConverter?,
        targetSampleRate: Double,
        outputFormat: AVAudioFormat
    ) -> [Float]? {
        if let converter = converter {
            let frameCapacity = AVAudioFrameCount(
                Double(buffer.frameLength) * targetSampleRate / buffer.format.sampleRate
            )
            
            guard let convertedBuffer = AVAudioPCMBuffer(
                pcmFormat: outputFormat,
                frameCapacity: frameCapacity
            ) else { return nil }
            
            var error: NSError?
            let status = converter.convert(to: convertedBuffer, error: &error) { inNumPackets, outStatus in
                outStatus.pointee = .haveData
                return buffer
            }
            
            guard status != .error, let channelData = convertedBuffer.floatChannelData?[0] else {
                return nil
            }
            
            return Array(UnsafeBufferPointer(
                start: channelData,
                count: Int(convertedBuffer.frameLength)
            ))
        } else {
            // Already in correct format
            guard let channelData = buffer.floatChannelData?[0] else { return nil }
            return Array(UnsafeBufferPointer(
                start: channelData,
                count: Int(buffer.frameLength)
            ))
        }
    }
    
    /// Append extracted float samples to the recording buffer (actor-isolated)
    private func appendSamples(_ samples: [Float]) {
        guard isCurrentlyRecording else { return }
        audioBuffers.append(contentsOf: samples)
        publishLevel(of: samples)
    }
    
    /// Fold the loudness of a captured chunk into the smoothed level and emit it when the throttle allows
    private func publishLevel(of samples: [Float]) {
        guard !samples.isEmpty else { return }
        
        let meanSquare = samples.reduce(Float(0)) { $0 + $1 * $1 } / Float(samples.count)
        let decibels = 10 * log10(max(meanSquare, 1e-12))
        let range = Self.levelCeilingDecibels - Self.levelFloorDecibels
        let level = min(max((decibels - Self.levelFloorDecibels) / range, 0), 1)
        
        // Rise at once and fall gradually, so short syllables stay visible
        if level > smoothedLevel {
            smoothedLevel = level
        } else {
            smoothedLevel = smoothedLevel * Self.levelDecay + level * (1 - Self.levelDecay)
        }
        
        let now = ContinuousClock.now
        guard now - lastLevelEmission >= Self.levelInterval else { return }
        lastLevelEmission = now
        levelContinuation.yield(smoothedLevel)
    }
}

// MARK: - Errors
enum AudioCaptureError: LocalizedError {
    case alreadyRecording
    case formatError
    case permissionDenied
    
    var errorDescription: String? {
        switch self {
        case .alreadyRecording:
            return "Recording is already in progress"
        case .formatError:
            return "Failed to configure audio format"
        case .permissionDenied:
            return "Microphone permission denied"
        }
    }
}
