import AppKit
import SwiftUI

/// The About pane with the logo the app bundle carries and the app's update controls.
struct AboutView: View {
    let version: AppVersion
    @ObservedObject var updates: UpdateController

    var body: some View {
        AboutPane(
            logo: Bundle.main.image(forResource: "AppIcon"),
            version: version,
            updates: updates.controls,
            checksAutomatically: $updates.checksAutomatically,
            checkForUpdates: updates.checkNow
        )
    }
}
