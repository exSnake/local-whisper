/// A Parakeet model in memory, ready to decode audio.
protocol LoadedParakeetModel: Sendable {
    /// The text spoken in 16 kHz mono `samples`, with decoding biased towards the terms in `vocabulary`.
    func transcribe(_ samples: [Float], vocabulary: [String]) async throws -> String
}
