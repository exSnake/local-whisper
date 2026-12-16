@preconcurrency import WhisperKit

extension WhisperKit: LoadedWhisperModel {
    var folderPath: String? {
        modelFolder?.path
    }

    func encode(_ text: String) -> (tokens: [Int], specialTokenBegin: Int)? {
        guard let tokenizer else { return nil }
        return (tokenizer.encode(text: text), tokenizer.specialTokens.specialTokenBegin)
    }

    nonisolated(nonsending) func transcribe(_ samples: [Float], options: DecodingOptions) async throws -> [String] {
        try await transcribe(audioArray: samples, decodeOptions: options).map(\.text)
    }
}
