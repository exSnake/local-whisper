/// The speech engine a catalog model runs on.
enum ModelEngine: Sendable {
    /// WhisperKit, with models from `argmaxinc/whisperkit-coreml`.
    case whisper
    /// FluidAudio, with NVIDIA Parakeet models converted to CoreML.
    case parakeet
}
