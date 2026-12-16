/// What an engine needs to transcribe one recording.
struct TranscriptionRequest: Sendable {
    /// The recording, 16 kHz mono.
    let audio: AudioData
    /// The language code to transcribe in, or an empty string to let the engine detect the language.
    let language: String
    /// Words and phrases to favour, in the user's order.
    let vocabulary: Vocabulary
}
