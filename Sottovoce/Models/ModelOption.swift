import Foundation

/// A model offered in Settings and the engine that runs it.
struct ModelOption: Identifiable, Sendable {
    /// The id saved in the settings. For Whisper models it is the folder name in `argmaxinc/whisperkit-coreml`.
    let id: String
    let engine: ModelEngine
    let name: String
    let size: String
    let description: String
    /// Whether the model transcribes in the language the user picks. A model without it detects the language
    /// of each recording.
    let acceptsLanguageChoice: Bool

    /// The model chosen when none is saved, and the one loaded when another fails to load.
    static let defaultID = "openai_whisper-large-v3-v20240930_turbo_632MB"

    /// Parakeet TDT Ultra, run by FluidAudio.
    static let parakeetUltraID = "fluidaudio_parakeet-tdt-ultra"

    /// The models offered in Settings, in display order.
    static let all: [ModelOption] = [
        whisper(id: "openai_whisper-large-v3-v20240930_turbo_632MB", name: "Whisper Large v3 Turbo", size: "632MB", description: "Default. Fast, multilingual, compressed"),
        ModelOption(id: parakeetUltraID, engine: .parakeet, name: "Parakeet Ultra", size: "~630MB", description: "Fastest. 25 European languages, detected automatically", acceptsLanguageChoice: false),
        whisper(id: "openai_whisper-large-v3-v20240930_turbo", name: "Whisper Large v3 Turbo Full", size: "~1.6GB", description: "Uncompressed Turbo, same speed with more memory"),
        whisper(id: "openai_whisper-large-v3-v20240930_626MB", name: "Whisper Large v3", size: "626MB", description: "Best accuracy, compressed, slower than Turbo"),
        whisper(id: "openai_whisper-large-v3-v20240930", name: "Whisper Large v3 Full", size: "~1.6GB", description: "Uncompressed Large v3, needs the most memory"),
        whisper(id: "openai_whisper-small_216MB", name: "Whisper Small", size: "216MB", description: "Low memory, lower accuracy"),
        whisper(id: "openai_whisper-medium", name: "Whisper Medium", size: "~1.5GB", description: "Legacy, kept for existing setups")
    ]

    /// Whether `id` names one of the offered models.
    static func isOffered(_ id: String) -> Bool {
        all.contains { $0.id == id }
    }

    private static func whisper(id: String, name: String, size: String, description: String) -> ModelOption {
        ModelOption(id: id, engine: .whisper, name: name, size: size, description: description, acceptsLanguageChoice: true)
    }
}
