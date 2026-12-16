extension MenuBarStatus {
    /// The status of the running app, read from the objects the popover and the status item follow.
    @MainActor
    init(session: DictationSession, models: ModelController, preferences: Preferences, permissions: PermissionsService, recovery: PermissionRecovery) {
        self.init(
            state: session.state,
            model: models.currentOption,
            isModelLoaded: models.isModelLoaded,
            loadProgress: models.loadProgress,
            language: preferences.language,
            microphoneGranted: permissions.microphoneGranted,
            accessibilityGranted: permissions.accessibilityGranted,
            needsRelaunch: recovery.needsRelaunch,
            lastTranscription: session.lastTranscription,
            deliveryFailure: session.deliveryFailure,
            modelNotice: ModelNotice(
                pendingID: models.pendingModelID,
                catalog: models.catalog,
                dictationIsBusy: session.isBusy,
                loadFailure: models.loadFailure
            )
        )
    }
}
