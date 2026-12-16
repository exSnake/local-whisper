import WhisperKit
@testable import Sottovoce

/// A loaded Whisper model that returns scripted segments and records what it was asked.
final class FakeWhisperModel: LoadedWhisperModel, @unchecked Sendable {
    var folderPath: String? = "/models/fake"
    /// The tokens `encode` returns, or nil to act as a model without a tokenizer.
    var tokens: [Int]? = [1, 2, 3]
    var specialTokenBegin = 50_257
    var segments = ["hello world"]
    private(set) var encodedTexts: [String] = []
    private(set) var decodingOptions: [DecodingOptions] = []

    func encode(_ text: String) -> (tokens: [Int], specialTokenBegin: Int)? {
        encodedTexts.append(text)
        return tokens.map { ($0, specialTokenBegin) }
    }

    nonisolated(nonsending) func transcribe(_ samples: [Float], options: DecodingOptions) async throws -> [String] {
        decodingOptions.append(options)
        return segments
    }
}
