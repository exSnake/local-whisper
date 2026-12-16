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

    @Test func copiedKeys() {
        #expect(LegacySettingsMigration.keys == [
            "hotkeyKeyCode", "hotkeyModifiers", "selectedModel", "language", "customVocabulary",
            "useClipboardFallback", "useSimulateKeypresses", "muteAudioWhileRecording", "showOverlayIndicator",
            "overlayEdge", "overlayPosition", "overlayScreen",
            "proxyEnabled", "proxyHost", "proxyPort", "proxyType",
        ])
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

        LegacySettingsMigration.runIfNeeded(into: current.defaults, legacyDomains: [legacy.name])

        #expect(current.defaults.persistentDomain(forName: legacy.name)?.keys.sorted() == ["language"])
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

    @Test func marksAsDoneEvenWithNoPreviousSettings() {
        let current = IsolatedDefaults()
        LegacySettingsMigration.runIfNeeded(into: current.defaults, legacyDomains: ["sottovoce-tests.missing.\(UUID().uuidString)"])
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
}
