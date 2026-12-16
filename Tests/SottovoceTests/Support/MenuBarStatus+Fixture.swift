@testable import Sottovoce

extension MenuBarStatus {
    /// A status with the default model loaded, English, both permissions and no transcription,
    /// changed by the arguments a test names.
    static func fixture(
        state: TranscriptionState = .idle,
        model: ModelOption? = ModelOption.all[0],
        isModelLoaded: Bool = true,
        loadProgress: Double = 0,
        language: String = "en",
        microphoneGranted: Bool = true,
        accessibilityGranted: Bool = true,
        lastTranscription: String = "",
        sessionNotice: String? = nil,
        modelNotice: String? = nil
    ) -> MenuBarStatus {
        MenuBarStatus(
            state: state,
            model: model,
            isModelLoaded: isModelLoaded,
            loadProgress: loadProgress,
            language: language,
            microphoneGranted: microphoneGranted,
            accessibilityGranted: accessibilityGranted,
            lastTranscription: lastTranscription,
            sessionNotice: sessionNotice,
            modelNotice: modelNotice
        )
    }
}
