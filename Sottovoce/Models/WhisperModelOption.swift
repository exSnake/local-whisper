import Foundation

/// A Whisper model offered in Settings, identified by its id in `argmaxinc/whisperkit-coreml`.
struct WhisperModelOption: Identifiable {
    let id: String
    let name: String
    let size: String
    let description: String

    /// The model chosen when none is saved, and the one loaded when another fails to load.
    static let defaultID = "openai_whisper-large-v3-v20240930_turbo_632MB"

    /// The models offered in Settings, in display order.
    static let all: [WhisperModelOption] = [
        WhisperModelOption(id: "openai_whisper-large-v3-v20240930_turbo_632MB", name: "Whisper Large v3 Turbo", size: "632MB", description: "Default. Fast, multilingual, compressed"),
        WhisperModelOption(id: "openai_whisper-large-v3-v20240930_turbo", name: "Whisper Large v3 Turbo Full", size: "~1.6GB", description: "Uncompressed Turbo, same speed with more memory"),
        WhisperModelOption(id: "openai_whisper-large-v3-v20240930_626MB", name: "Whisper Large v3", size: "626MB", description: "Best accuracy, compressed, slower than Turbo"),
        WhisperModelOption(id: "openai_whisper-large-v3-v20240930", name: "Whisper Large v3 Full", size: "~3GB", description: "Uncompressed Large v3, needs the most memory"),
        WhisperModelOption(id: "openai_whisper-small_216MB", name: "Whisper Small", size: "216MB", description: "Low memory, lower accuracy"),
        WhisperModelOption(id: "openai_whisper-medium", name: "Whisper Medium", size: "~1.5GB", description: "Legacy, kept for existing setups")
    ]

    /// Whether `id` names one of the offered models.
    static func isOffered(_ id: String) -> Bool {
        all.contains { $0.id == id }
    }
}
