import Foundation

enum TranscriptionError: LocalizedError {
    case modelNotLoaded
    case audioTooShort
    
    var errorDescription: String? {
        switch self {
        case .modelNotLoaded:
            return "Whisper model is not loaded"
        case .audioTooShort:
            return "Audio is too short to transcribe"
        }
    }
}
