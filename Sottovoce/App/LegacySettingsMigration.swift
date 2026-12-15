import Foundation

/// Copies the settings saved under the app's previous bundle id into the current defaults domain.
///
/// It runs once: it copies only when the current domain holds none of the app's settings, and
/// records a marker afterwards so later launches skip it. The previous domain is left untouched.
enum LegacySettingsMigration {
    /// The defaults domain of builds published under the previous name.
    static let legacyDomain = "com.localwhisper.app"

    /// The settings keys the app reads, copied when present in the previous domain.
    static let keys = [
        "hotkeyKeyCode",
        "hotkeyModifiers",
        "selectedModel",
        "language",
        "customVocabulary",
        "useClipboardFallback",
        "useSimulateKeypresses",
        "muteAudioWhileRecording",
        "showOverlayIndicator",
        "overlayEdge",
        "overlayPosition",
        "overlayScreen",
        "proxyEnabled",
        "proxyHost",
        "proxyPort",
        "proxyType"
    ]

    private static let markerKey = "legacySettingsMigrated"

    /// Copies the previous settings into `defaults` unless this already ran or `defaults` has settings of its own.
    static func runIfNeeded(into defaults: UserDefaults = .standard) {
        guard !defaults.bool(forKey: markerKey) else { return }
        defer { defaults.set(true, forKey: markerKey) }

        guard !keys.contains(where: { defaults.object(forKey: $0) != nil }),
              let legacy = defaults.persistentDomain(forName: legacyDomain) else { return }

        for key in keys {
            if let value = legacy[key] {
                defaults.set(value, forKey: key)
            }
        }
    }
}
