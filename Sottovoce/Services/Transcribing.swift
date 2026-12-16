import Foundation

/// Turns recorded audio into text.
protocol Transcribing: Actor {
    /// Whether a model is ready to transcribe.
    var isModelLoaded: Bool { get }
    /// Transcribe `audio`. An empty `language` asks the model to detect it; `prompt` lists words to favour.
    func transcribe(_ audio: AudioData, language: String, prompt: String?) async throws -> String
}
