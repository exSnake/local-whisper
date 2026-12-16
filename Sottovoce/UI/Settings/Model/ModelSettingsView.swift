import SwiftUI

/// The Model pane wired to the saved choice and the model controller.
struct ModelSettingsView: View {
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
                current: models.currentOption
            ),
            language: $preferences.language,
            statusMessage: nil,
            select: { models.select($0) }
        )
    }
}
