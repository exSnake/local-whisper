import Foundation

/// A model offered in Settings and the engine that runs it.
struct ModelOption: Identifiable, Equatable, Sendable {
    /// The id saved in the settings. For Whisper models it is the folder name in `argmaxinc/whisperkit-coreml`.
    let id: String
    let engine: ModelEngine
    let name: String
    let size: String
    let description: String
    /// Whether the model transcribes in the language the user picks. A model without it detects the language
    /// of each recording.
    let acceptsLanguageChoice: Bool

    /// Parakeet TDT Ultra, run by FluidAudio.
    static let parakeetUltraID = "fluidaudio_parakeet-tdt-ultra"

    /// Whisper Large v3 Turbo, compressed.
    static let whisperTurboID = "openai_whisper-large-v3-v20240930_turbo_632MB"

    /// The language codes Parakeet Ultra transcribes.
    static let parakeetLanguages: Set<String> = [
        "bg", "cs", "da", "de", "el", "en", "es", "et", "fi", "fr", "hr", "hu", "it",
        "lt", "lv", "mt", "nl", "pl", "pt", "ro", "ru", "sk", "sl", "sv", "uk",
    ]

    /// The model chosen when none is saved: Parakeet Ultra, or Whisper Turbo when `language` is a code
    /// Parakeet Ultra does not transcribe. An empty `language` asks for detection.
    static func defaultID(language: String) -> String {
        language.isEmpty || parakeetLanguages.contains(language) ? parakeetUltraID : whisperTurboID
    }

    /// The model loaded once in place of `id` when `id` fails to load: Parakeet Ultra for Whisper Turbo,
    /// Whisper Turbo for every other model.
    static func fallbackID(for id: String) -> String {
        id == whisperTurboID ? parakeetUltraID : whisperTurboID
    }

    /// The models offered in Settings, in display order.
    static let all: [ModelOption] = [
        ModelOption(id: parakeetUltraID, engine: .parakeet, name: "Parakeet Ultra", size: "630 MB", description: "The default. Fastest, 25 European languages detected automatically.", acceptsLanguageChoice: false),
        whisper(id: whisperTurboID, name: "Whisper Large v3 Turbo", size: "632 MB", description: "Fast and multilingual, in the language you pick."),
        whisper(id: "openai_whisper-large-v3-v20240930_turbo", name: "Whisper Large v3 Turbo Full", size: "1.6 GB", description: "Turbo uncompressed. Same speed, more memory."),
        whisper(id: "openai_whisper-large-v3-v20240930_626MB", name: "Whisper Large v3", size: "626 MB", description: "Most accurate. Slower than Turbo."),
        whisper(id: "openai_whisper-large-v3-v20240930", name: "Whisper Large v3 Full", size: "1.6 GB", description: "Large v3 uncompressed. Uses the most memory."),
        whisper(id: "openai_whisper-small_216MB", name: "Whisper Small", size: "216 MB", description: "Low memory, lower accuracy."),
        whisper(id: "openai_whisper-medium", name: "Whisper Medium", size: "1.5 GB", description: "Older model, kept for existing setups.")
    ]

    /// Whether `id` names one of the offered models.
    static func isOffered(_ id: String) -> Bool {
        all.contains { $0.id == id }
    }

    private static func whisper(id: String, name: String, size: String, description: String) -> ModelOption {
        ModelOption(id: id, engine: .whisper, name: name, size: size, description: description, acceptsLanguageChoice: true)
    }
}
