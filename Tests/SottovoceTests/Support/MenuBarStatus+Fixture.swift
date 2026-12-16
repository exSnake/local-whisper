@testable import Sottovoce

extension MenuBarStatus {
    /// A status with the default model loaded, English, both permissions, the Accessibility name of macOS 26 and no transcription,
    /// changed by the arguments a test names.
    static func fixture(
        state: TranscriptionState = .idle,
        model: ModelOption? = ModelOption.option(ModelOption.whisperTurboID),
        isModelLoaded: Bool = true,
        loadPhase: ModelLoadPhase = .idle,
        language: String = "en",
        microphoneGranted: Bool = true,
        accessibilityGranted: Bool = true,
        accessibilityName: AccessibilityPermissionName = .accessibility,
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
            accessibilityName: accessibilityName,
            needsRelaunch: needsRelaunch,
            lastTranscription: lastTranscription,
            deliveryFailure: deliveryFailure,
            modelNotice: modelNotice
        )
    }
}
