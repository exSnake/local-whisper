/// The settings dictation reads, each read at the moment it is used rather than when dictation starts.
@MainActor
struct DictationSettings {
    /// A language code, or an empty string to let the model detect the language.
    let language: () -> String
    let vocabulary: () -> Vocabulary
    let mutesOutputWhileRecording: () -> Bool
    /// Whether the text is typed as keypresses instead of pasted.
    let simulatesKeypresses: () -> Bool
}

extension DictationSettings {
    /// Reads each setting from `preferences` as it stands when asked.
    init(preferences: Preferences) {
        self.init(
            language: { preferences.language },
            vocabulary: { preferences.vocabulary },
            mutesOutputWhileRecording: { preferences.muteAudioWhileRecording },
            simulatesKeypresses: { preferences.useSimulateKeypresses }
        )
    }
}
