import Foundation
import Testing
@testable import Sottovoce

struct LegacySettingsMigrationTests {
    @Test func legacyDomainNames() {
        #expect(LegacySettingsMigration.legacyBundleDomain == "com.localwhisper.app")
        #expect(LegacySettingsMigration.legacyExecutableDomain == "LocalWhisper")
    }

    @Test func bundledCopySearchesTheBundleDomainFirst() {
        #expect(LegacySettingsMigration.legacyDomains(runsInBundle: true) == ["com.localwhisper.app", "LocalWhisper"])
    }

    @Test func bareExecutableSearchesTheExecutableDomainFirst() {
        #expect(LegacySettingsMigration.legacyDomains(runsInBundle: false) == ["LocalWhisper", "com.localwhisper.app"])
    }

    @Test func copiesEverySettingTheAppReads() {
        let current = IsolatedDefaults()
        let legacy = IsolatedDefaults()
        let settings: [String: Any] = [
            "hotkeyKeyCode": 96,
            "hotkeyModifiers": 1_048_576,
            "selectedModel": "openai_whisper-small_216MB",
            "language": "it",
            "customVocabulary": ["Sottovoce", "WhisperKit"],
            "useClipboardFallback": false,
            "useSimulateKeypresses": true,
            "muteAudioWhileRecording": false,
            "showOverlayIndicator": false,
            "overlayEdge": "right",
            "overlayPosition": 0.25,
            "overlayScreen": "SCREEN-UUID",
            "proxyEnabled": true,
            "proxyHost": "proxy.test",
            "proxyPort": "3128",
            "proxyType": "SOCKS5",
        ]
        for (key, value) in settings {
            legacy.defaults.set(value, forKey: key)
        }
        legacy.defaults.set("something", forKey: "unrelatedKey")

        LegacySettingsMigration.runIfNeeded(into: current.defaults, legacyDomains: [legacy.name])

        var migrated = current.defaults.persistentDomain(forName: current.name) ?? [:]
        #expect(migrated.removeValue(forKey: "legacySettingsMigrated") as? Bool == true)
        #expect(NSDictionary(dictionary: migrated).isEqual(to: settings))
        #expect(Set(LegacySettingsMigration.keys) == Set(settings.keys))
    }

    @Test func copiesEveryKnownSettingAndLeavesTheRest() {
        let current = IsolatedDefaults()
        let legacy = IsolatedDefaults()
        legacy.defaults.set("it", forKey: "language")
        legacy.defaults.set(49, forKey: "hotkeyKeyCode")
        legacy.defaults.set(["Sottovoce", "WhisperKit"], forKey: "customVocabulary")
        legacy.defaults.set(false, forKey: "muteAudioWhileRecording")
        legacy.defaults.set("something", forKey: "unrelatedKey")

        LegacySettingsMigration.runIfNeeded(into: current.defaults, legacyDomains: [legacy.name])

        #expect(current.defaults.string(forKey: "language") == "it")
        #expect(current.defaults.integer(forKey: "hotkeyKeyCode") == 49)
        #expect(current.defaults.stringArray(forKey: "customVocabulary") == ["Sottovoce", "WhisperKit"])
        #expect(current.defaults.object(forKey: "muteAudioWhileRecording") as? Bool == false)
        #expect(current.defaults.object(forKey: "unrelatedKey") == nil)
        #expect(current.defaults.bool(forKey: "legacySettingsMigrated"))
    }

    @Test func leavesThePreviousDomainUntouched() {
        let current = IsolatedDefaults()
        let legacy = IsolatedDefaults()
        legacy.defaults.set("it", forKey: "language")
        legacy.defaults.set(true, forKey: "proxyEnabled")
        legacy.defaults.set("something", forKey: "unrelatedKey")
        let before = NSDictionary(dictionary: current.defaults.persistentDomain(forName: legacy.name) ?? [:])

        LegacySettingsMigration.runIfNeeded(into: current.defaults, legacyDomains: [legacy.name])

        let after = NSDictionary(dictionary: current.defaults.persistentDomain(forName: legacy.name) ?? [:])
        #expect(before.count == 3)
        #expect(after == before)
    }

    @Test func runsOnlyOnce() {
        let current = IsolatedDefaults()
        let legacy = IsolatedDefaults()
        LegacySettingsMigration.runIfNeeded(into: current.defaults, legacyDomains: [legacy.name])
        #expect(current.defaults.bool(forKey: "legacySettingsMigrated"))

        legacy.defaults.set("it", forKey: "language")
        LegacySettingsMigration.runIfNeeded(into: current.defaults, legacyDomains: [legacy.name])

        #expect(current.defaults.object(forKey: "language") == nil)
    }

    @Test func skipsWhenTheCurrentDomainHasAnySettingOfItsOwn() {
        let current = IsolatedDefaults()
        let legacy = IsolatedDefaults()
        current.defaults.set(true, forKey: "proxyEnabled")
        legacy.defaults.set("it", forKey: "language")

        LegacySettingsMigration.runIfNeeded(into: current.defaults, legacyDomains: [legacy.name])

        #expect(current.defaults.object(forKey: "language") == nil)
        #expect(current.defaults.bool(forKey: "legacySettingsMigrated"))
    }

    @Test func settingSavedAsFalseStillCountsAsTheAppsOwn() {
        let current = IsolatedDefaults()
        let legacy = IsolatedDefaults()
        current.defaults.set(false, forKey: "useClipboardFallback")
        legacy.defaults.set("it", forKey: "language")

        LegacySettingsMigration.runIfNeeded(into: current.defaults, legacyDomains: [legacy.name])

        #expect(current.defaults.object(forKey: "language") == nil)
        #expect(current.defaults.bool(forKey: "legacySettingsMigrated"))
    }

    @Test(arguments: LegacySettingsMigration.keys)
    func anyEmptyOrZeroSettingOfItsOwnSkipsTheImport(key: String) {
        let current = IsolatedDefaults()
        let legacy = IsolatedDefaults()
        current.defaults.set(emptyValue(for: key), forKey: key)
        legacy.defaults.set("it", forKey: "language")
        legacy.defaults.set("proxy.test", forKey: "proxyHost")

        LegacySettingsMigration.runIfNeeded(into: current.defaults, legacyDomains: [legacy.name])

        let domain = current.defaults.persistentDomain(forName: current.name) ?? [:]
        #expect(Set(domain.keys) == [key, "legacySettingsMigrated"])
        #expect(current.defaults.bool(forKey: "legacySettingsMigrated"))
    }

    @Test func marksAsDoneEvenWithNoPreviousSettings() {
        let current = IsolatedDefaults()
        LegacySettingsMigration.runIfNeeded(into: current.defaults, legacyDomains: [current.name + "-missing"])
        #expect(current.defaults.bool(forKey: "legacySettingsMigrated"))
    }

    @Test func takesTheFirstDomainThatHoldsAnySetting() {
        let current = IsolatedDefaults()
        let unrelated = IsolatedDefaults()
        let first = IsolatedDefaults()
        let second = IsolatedDefaults()
        unrelated.defaults.set(1, forKey: "unrelatedKey")
        first.defaults.set("fr", forKey: "language")
        second.defaults.set("de", forKey: "language")
        second.defaults.set("openai_whisper-medium", forKey: "selectedModel")

        LegacySettingsMigration.runIfNeeded(
            into: current.defaults,
            legacyDomains: [unrelated.name, first.name, second.name]
        )

        #expect(current.defaults.string(forKey: "language") == "fr")
        #expect(current.defaults.object(forKey: "selectedModel") == nil)
    }

    private func emptyValue(for key: String) -> Any {
        switch key {
        case "hotkeyKeyCode", "hotkeyModifiers": 0
        case "overlayPosition": 0.0
        case "customVocabulary": [String]()
        case "useClipboardFallback", "useSimulateKeypresses", "muteAudioWhileRecording", "showOverlayIndicator", "proxyEnabled": false
        default: ""
        }
    }
}
