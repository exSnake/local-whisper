import Foundation

/// Container for captured audio data in whisper-compatible format
struct AudioData {
    /// Audio samples as Float32 array (16kHz mono)
    let samples: [Float]
    
    /// The sample rate Whisper expects, shared by every recording.
    static let sampleRate = 16000

    /// Sample rate (always 16000 for Whisper)
    var sampleRate: Int { Self.sampleRate }
    
    /// Duration in seconds
    var duration: TimeInterval {
        Double(samples.count) / Double(sampleRate)
    }
    
    /// Check if audio is too short to transcribe
    var isTooShort: Bool {
        duration < 0.5
    }
}
