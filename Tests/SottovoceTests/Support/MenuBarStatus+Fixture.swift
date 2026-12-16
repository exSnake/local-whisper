@testable import Sottovoce

extension MenuBarStatus {
    /// A status with the default model loaded, English, both permissions and no transcription,
    /// changed by the arguments a test names.
    static func fixture(
        state: TranscriptionState = .idle,
        model: ModelOption? = ModelOption.option(ModelOption.whisperTurboID),
        isModelLoaded: Bool = true,
        loadPhase: ModelLoadPhase = .idle,
        language: String = "en",
        microphoneGranted: Bool = true,
        accessibilityGranted: Bool = true,
        needsRelaunch: Bool = false,
        lastTranscription: String = "",
        deliveryFailure: DeliveryFailure? = nil,
        modelNotice: ModelNotice? = nil
    ) -> MenuBarStatus {
        MenuBarStatus(
            state: state,
            model: model,
            isModelLoaded: isModelLoaded,
            loadPhase: loadPhase,
            language: language,
            microphoneGranted: microphoneGranted,
            accessibilityGranted: accessibilityGranted,
            needsRelaunch: needsRelaunch,
            lastTranscription: lastTranscription,
            deliveryFailure: deliveryFailure,
            modelNotice: modelNotice
        )
    }
}
