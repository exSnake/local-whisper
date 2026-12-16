import SwiftUI

/// The About pane's update controls: a check on demand and the automatic checks toggle.
struct AboutUpdates: View {
    let controls: UpdateControls
    @Binding var checksAutomatically: Bool
    let checkForUpdates: () -> Void

    var body: some View {
        VStack(spacing: SettingsMetrics.aboutUpdatesSpacing) {
            Button("Check for Updates…", action: checkForUpdates)
                .disabled(!controls.canCheck)
            Toggle("Check for updates automatically", isOn: $checksAutomatically)
                .toggleStyle(.checkbox)
        }
    }
}
