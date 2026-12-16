import AppKit
import SwiftUI

/// The app's logo, name, version, privacy line, update controls and credits.
struct AboutPane: View {
    /// The app icon, or nil to draw the logo when the app runs outside a bundle.
    let logo: NSImage?
    let version: AppVersion
    /// The update controls, or nil to leave them out.
    var updates: UpdateControls? = nil
    var checksAutomatically: Binding<Bool> = .constant(false)
    var checkForUpdates: () -> Void = {}

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 24)
            logoView
            Text("Sottovoce")
                .font(.system(size: SettingsMetrics.aboutNameSize, weight: .bold))
                .padding(.top, 14)
            Text(version.text)
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.top, 2)
            Text("Speech to text on your Mac, inserted at the cursor.")
                .padding(.top, 16)
            Label("Audio and transcripts stay on this Mac.", systemImage: "lock.fill")
                .font(.callout)
                .foregroundStyle(.secondary)
                .labelStyle(AccentIconLabelStyle())
                .padding(.top, 8)
            if let updates {
                AboutUpdates(controls: updates, checksAutomatically: checksAutomatically, checkForUpdates: checkForUpdates)
                    .padding(.top, SettingsMetrics.aboutUpdatesTop)
            }
            Spacer(minLength: SettingsMetrics.aboutCreditsSpacing)
            AboutCredits()
                .padding(.bottom, 20)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private var logoView: some View {
        if let logo {
            Image(nsImage: logo)
                .resizable()
                .frame(width: SettingsMetrics.aboutLogoSize, height: SettingsMetrics.aboutLogoSize)
                .accessibilityHidden(true)
        } else {
            AppLogo(size: SettingsMetrics.aboutLogoSize * 0.8)
                .frame(width: SettingsMetrics.aboutLogoSize, height: SettingsMetrics.aboutLogoSize)
        }
    }
}
