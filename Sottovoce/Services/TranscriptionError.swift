import Foundation

enum TranscriptionError: LocalizedError {
    case modelNotLoaded
    case audioTooShort
    case unknownModel(String)
    
    var errorDescription: String? {
        switch self {
        case .modelNotLoaded:
            return "The transcription model is not loaded"
        case .audioTooShort:
            return "Audio is too short to transcribe"
        case .unknownModel(let id):
            return "No model named \(id)"
        }
    }
}
