import AppKit
import Testing
@testable import Sottovoce

struct MenuBarStatusTests {
    private let turbo = ModelOption.all[0]
    private let parakeet = ModelOption.all.first { $0.id == ModelOption.parakeetUltraID }!

    @Test func readyShowsTheHintAndTheLoadedModel() {
        let ready = MenuBarStatus.fixture()

        #expect(ready.statusLine == "Ready")
        #expect(ready.tone == .ready)
        #expect(ready.block == .hint("Hold to talk. Double-tap for hands-free."))
        #expect(ready.model == .init(title: "Whisper Large v3 Turbo", detail: "English", mark: .loaded, notice: nil))
        #expect(!ready.showsPermissions)
        #expect(ready.accessibilityLabel == "Sottovoce, Ready")
    }

    @Test func dictationStatesReplaceTheHint() {
        #expect(MenuBarStatus.fixture(state: .recording).block == .recording)
        #expect(MenuBarStatus.fixture(state: .recording).tone == .recording)
        #expect(MenuBarStatus.fixture(state: .transcribing).block == .transcribing)
        #expect(MenuBarStatus.fixture(state: .transcribing).statusLine == "Transcribing")
        #expect(MenuBarStatus.fixture(state: .error("Too short to transcribe")).block == .error("Too short to transcribe"))
        #expect(MenuBarStatus.fixture(state: .error("x")).statusLine == "Last dictation failed")
        #expect(MenuBarStatus.fixture(state: .error("x")).tone == .attention)
    }

    @Test func anIdleStateShowsNoErrorLeftFromTheLastDictation() {
        let idle = MenuBarStatus.fixture(state: .idle)

        #expect(idle.statusLine == "Ready")
        #expect(idle.block == .hint("Hold to talk. Double-tap for hands-free."))
    }

    @Test func aMissingMicrophoneWaitsToLoadTheModel() {
        let missing = MenuBarStatus.fixture(isModelLoaded: false, microphoneGranted: false)

        #expect(missing.statusLine == "Needs Microphone access")
        #expect(missing.tone == .attention)
        #expect(missing.block == .none)
        #expect(missing.showsPermissions)
        #expect(missing.model == .init(title: "No model loaded", detail: "Loads after Microphone access is allowed.", mark: .none, notice: nil))
    }

    @Test func aMissingAccessibilityPermissionNeedsAttention() {
        let missing = MenuBarStatus.fixture(accessibilityGranted: false)

        #expect(missing.statusLine == "Needs Accessibility access")
        #expect(missing.tone == .attention)
        #expect(missing.block == .none)
        #expect(missing.showsPermissions)
    }

    @Test func aDownloadShowsItsProgress() {
        let downloading = MenuBarStatus.fixture(isModelLoaded: false, loadProgress: 0.339)

        #expect(downloading.statusLine == "Downloading model")
        #expect(downloading.tone == .busy)
        #expect(downloading.model == .init(title: "Whisper Large v3 Turbo", detail: "33%", mark: .progress(0.339), notice: nil))
    }

    @Test func aLoadWithoutProgressSaysItIsLoading() {
        let loading = MenuBarStatus.fixture(isModelLoaded: false)

        #expect(loading.statusLine == "Loading model")
        #expect(loading.model.title == "Loading Whisper Large v3 Turbo")
    }

    @Test func aFailedLoadShowsTheModelControllerMessage() {
        let failed = MenuBarStatus.fixture(isModelLoaded: false, modelNotice: "Could not load Parakeet Ultra")

        #expect(failed.statusLine == "No model loaded")
        #expect(failed.tone == .attention)
        #expect(failed.model == .init(title: "No model loaded", detail: nil, mark: .none, notice: "Could not load Parakeet Ultra"))
    }

    @Test func aLoadedModelKeepsAModelNotice() {
        let deferred = MenuBarStatus.fixture(state: .recording, modelNotice: "Switches after this recording")

        #expect(deferred.model.mark == .loaded)
        #expect(deferred.model.notice == "Switches after this recording")
    }

    @Test func theSessionNoticeIsPassedThrough() {
        #expect(MenuBarStatus.fixture(sessionNotice: "Copied instead of pasted").sessionNotice == "Copied instead of pasted")
        #expect(MenuBarStatus.fixture().sessionNotice == nil)
    }

    @Test func aModelThatDetectsTheLanguageSaysSo() {
        #expect(MenuBarStatus.fixture(model: parakeet, language: "it").model.detail == "Detects the language")
        #expect(MenuBarStatus.fixture(model: turbo, language: "").model.detail == "Detects the language")
        #expect(MenuBarStatus.fixture(model: turbo, language: "it").model.detail == "Italian")
    }

    @Test func anEmptyTranscriptionIsHidden() {
        #expect(MenuBarStatus.fixture(lastTranscription: "").lastTranscription == nil)
        #expect(MenuBarStatus.fixture(lastTranscription: "Ciao").lastTranscription == "Ciao")
    }

    @Test func eachToneSetsTheGlyph() {
        #expect(GlyphAppearance(tone: .ready).tint == nil)
        #expect(!GlyphAppearance(tone: .ready).dimmed)
        #expect(GlyphAppearance(tone: .busy).tint == nil)
        #expect(GlyphAppearance(tone: .busy).dimmed)
        #expect(GlyphAppearance(tone: .recording).tint == SottovoceColor.record)
        #expect(GlyphAppearance(tone: .transcribing).tint == SottovoceColor.accent)
        #expect(GlyphAppearance(tone: .attention).tint == .systemOrange)
    }
}
