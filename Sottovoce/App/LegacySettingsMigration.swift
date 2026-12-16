import Foundation

/// Copies the settings saved under the app's previous name into the current defaults domain.
///
/// It runs once: it copies only when the current domain holds none of the app's settings, and
/// records a marker afterwards so later launches skip it. The previous domains are left untouched.
enum LegacySettingsMigration {
    /// The defaults domain of app bundles published under the previous name.
    static let legacyBundleDomain = "com.localwhisper.app"

    /// The defaults domain of the previous executable run outside a bundle, named after the executable.
    static let legacyExecutableDomain = "LocalWhisper"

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
        runIfNeeded(into: defaults, legacyDomains: legacyDomains(runsInBundle: Bundle.main.bundleIdentifier != nil))
    }

    /// Copies the previous settings from the first of `legacyDomains` that holds any of them.
    static func runIfNeeded(into defaults: UserDefaults, legacyDomains: [String]) {
        guard !defaults.bool(forKey: markerKey) else { return }
        defer { defaults.set(true, forKey: markerKey) }

        guard !keys.contains(where: { defaults.object(forKey: $0) != nil }),
              let legacy = legacySettings(in: defaults, domains: legacyDomains) else { return }

        for key in keys {
            if let value = legacy[key] {
                defaults.set(value, forKey: key)
            }
        }
    }

    /// The previous domains in the order they are searched, starting with the one that matches how this copy runs.
    static func legacyDomains(runsInBundle: Bool) -> [String] {
        runsInBundle
            ? [legacyBundleDomain, legacyExecutableDomain]
            : [legacyExecutableDomain, legacyBundleDomain]
    }

    /// The first of `domains` holding any of the app's settings.
    private static func legacySettings(in defaults: UserDefaults, domains: [String]) -> [String: Any]? {
        domains.lazy
            .compactMap { defaults.persistentDomain(forName: $0) }
            .first { domain in keys.contains { domain[$0] != nil } }
    }
}
