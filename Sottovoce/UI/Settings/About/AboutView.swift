import AppKit
import SwiftUI

/// The About pane with the logo the app bundle carries.
struct AboutView: View {
    let version: AppVersion

    var body: some View {
        AboutPane(logo: Bundle.main.image(forResource: "AppIcon"), version: version)
    }
}
