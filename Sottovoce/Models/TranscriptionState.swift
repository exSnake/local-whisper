import Foundation

/// Represents the current state of the transcription workflow
enum TranscriptionState: Equatable, CustomStringConvertible {
    case idle
    case recording
    case transcribing
    case error(String)
    
    var description: String {
        switch self {
        case .idle:
            return "Ready"
        case .recording:
            return "Recording..."
        case .transcribing:
            return "Transcribing..."
        case .error(let message):
            return "Error: \(message)"
        }
    }
}
