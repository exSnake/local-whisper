import Foundation

enum AudioCaptureError: LocalizedError {
    case alreadyRecording
    case formatError
    
    var errorDescription: String? {
        switch self {
        case .alreadyRecording:
            return "Recording is already in progress"
        case .formatError:
            return "Failed to configure audio format"
        }
    }
}
