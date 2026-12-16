import WhisperKit

/// A Whisper model in memory, ready to decode audio.
protocol LoadedWhisperModel: AnyObject {
    /// Where the model files were loaded from, when known.
    var folderPath: String? { get }
    /// The tokens of `text` with the first special token id, or nil when the model has no tokenizer.
    func encode(_ text: String) -> (tokens: [Int], specialTokenBegin: Int)?
    /// Decodes 16 kHz mono `samples` with `options` and returns the text of each segment in order.
    nonisolated(nonsending) func transcribe(_ samples: [Float], options: DecodingOptions) async throws -> [String]
}
