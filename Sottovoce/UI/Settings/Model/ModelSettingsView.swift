import SwiftUI

/// The Model pane wired to the saved choice, the model controller and the dictation that holds a selection back.
struct ModelSettingsView: View {
    @EnvironmentObject var session: DictationSession
    @EnvironmentObject var preferences: Preferences
    @EnvironmentObject var models: ModelController

    var body: some View {
        ModelPane(
            state: ModelListState(
                catalog: models.catalog,
                selectedID: preferences.selectedModel,
                loadedID: models.loadedModelID,
                isModelLoaded: models.isModelLoaded,
                loadProgress: models.loadProgress,
                pendingID: models.pendingModelID,
                current: models.currentOption,
                notice: ModelNotice(
                    pendingID: models.pendingModelID,
                    catalog: models.catalog,
                    dictationIsBusy: session.isBusy,
                    loadFailure: models.loadFailure
                )
            ),
            language: $preferences.language,
            select: { models.select($0) }
        )
    }
}
