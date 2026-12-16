extension MenuBarStatus {
    /// The status of the running app, read from the objects the popover and the status item follow.
    /// `accessibilityName` is the name System Settings shows for the Accessibility permission.
    @MainActor
    init(
        session: DictationSession,
        models: ModelController,
        preferences: Preferences,
        permissions: PermissionsService,
        recovery: PermissionRecovery,
        accessibilityName: AccessibilityPermissionName
    ) {
        self.init(
            state: session.state,
            model: models.currentOption,
            isModelLoaded: models.isModelLoaded,
            loadPhase: models.loadPhase,
            language: preferences.language,
            microphoneGranted: permissions.microphoneGranted,
            accessibilityGranted: permissions.accessibilityGranted,
            accessibilityName: accessibilityName,
            needsRelaunch: recovery.needsRelaunch,
            lastTranscription: session.lastTranscription,
            deliveryFailure: session.deliveryFailure,
            modelNotice: ModelNotice(
                pendingID: models.queuedModelID,
                catalog: models.catalog,
                dictationIsBusy: session.isBusy,
                loadFailure: models.loadFailure
            )
        )
    }
}
