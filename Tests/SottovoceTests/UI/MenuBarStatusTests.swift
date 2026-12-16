import AppKit
import Testing
@testable import Sottovoce

struct MenuBarStatusTests {
    private let turbo = ModelOption.all[0]
    private let parakeet = ModelOption.all.first { $0.id == ModelOption.parakeetUltraID }!

    private func status(
        state: TranscriptionState = .idle,
        model: ModelOption? = ModelOption.all[0],
        isModelLoaded: Bool = true,
        loadProgress: Double = 0,
        language: String = "en",
        microphoneGranted: Bool = true,
        accessibilityGranted: Bool = true,
        lastTranscription: String = "",
        sessionNotice: String? = nil,
        modelNotice: String? = nil
    ) -> MenuBarStatus {
        MenuBarStatus(
            state: state,
            model: model,
            isModelLoaded: isModelLoaded,
            loadProgress: loadProgress,
            language: language,
            microphoneGranted: microphoneGranted,
            accessibilityGranted: accessibilityGranted,
            lastTranscription: lastTranscription,
            sessionNotice: sessionNotice,
            modelNotice: modelNotice
        )
    }

    @Test func readyShowsTheHintAndTheLoadedModel() {
        let ready = status()

        #expect(ready.statusLine == "Ready")
        #expect(ready.tone == .ready)
        #expect(ready.block == .hint("Hold to talk. Double-tap for hands-free."))
        #expect(ready.model == .init(title: "Whisper Large v3 Turbo", detail: "English", mark: .loaded, notice: nil))
        #expect(!ready.showsPermissions)
        #expect(ready.accessibilityLabel == "Sottovoce, Ready")
    }

    @Test func dictationStatesReplaceTheHint() {
        #expect(status(state: .recording).block == .recording)
        #expect(status(state: .recording).tone == .recording)
        #expect(status(state: .transcribing).block == .transcribing)
        #expect(status(state: .transcribing).statusLine == "Transcribing")
        #expect(status(state: .error("Too short to transcribe")).block == .error("Too short to transcribe"))
        #expect(status(state: .error("x")).statusLine == "Last dictation failed")
        #expect(status(state: .error("x")).tone == .attention)
    }

    @Test func anIdleStateShowsNoErrorLeftFromTheLastDictation() {
        let idle = status(state: .idle)

        #expect(idle.statusLine == "Ready")
        #expect(idle.block == .hint("Hold to talk. Double-tap for hands-free."))
    }

    @Test func aMissingMicrophoneWaitsToLoadTheModel() {
        let missing = status(isModelLoaded: false, microphoneGranted: false)

        #expect(missing.statusLine == "Needs Microphone access")
        #expect(missing.tone == .attention)
        #expect(missing.block == .none)
        #expect(missing.showsPermissions)
        #expect(missing.model == .init(title: "No model loaded", detail: "Loads after Microphone access is allowed.", mark: .none, notice: nil))
    }

    @Test func aMissingAccessibilityPermissionNeedsAttention() {
        let missing = status(accessibilityGranted: false)

        #expect(missing.statusLine == "Needs Accessibility access")
        #expect(missing.tone == .attention)
        #expect(missing.block == .none)
        #expect(missing.showsPermissions)
    }

    @Test func aDownloadShowsItsProgress() {
        let downloading = status(isModelLoaded: false, loadProgress: 0.339)

        #expect(downloading.statusLine == "Downloading model")
        #expect(downloading.tone == .busy)
        #expect(downloading.model == .init(title: "Whisper Large v3 Turbo", detail: "33%", mark: .progress(0.339), notice: nil))
    }

    @Test func aLoadWithoutProgressSaysItIsLoading() {
        let loading = status(isModelLoaded: false)

        #expect(loading.statusLine == "Loading model")
        #expect(loading.model.title == "Loading Whisper Large v3 Turbo")
    }

    @Test func aFailedLoadShowsTheModelControllerMessage() {
        let failed = status(isModelLoaded: false, modelNotice: "Could not load Parakeet Ultra")

        #expect(failed.statusLine == "No model loaded")
        #expect(failed.tone == .attention)
        #expect(failed.model == .init(title: "No model loaded", detail: nil, mark: .none, notice: "Could not load Parakeet Ultra"))
    }

    @Test func aLoadedModelKeepsAModelNotice() {
        let deferred = status(state: .recording, modelNotice: "Switches after this recording")

        #expect(deferred.model.mark == .loaded)
        #expect(deferred.model.notice == "Switches after this recording")
    }

    @Test func theSessionNoticeIsPassedThrough() {
        #expect(status(sessionNotice: "Copied instead of pasted").sessionNotice == "Copied instead of pasted")
        #expect(status().sessionNotice == nil)
    }

    @Test func aModelThatDetectsTheLanguageSaysSo() {
        #expect(status(model: parakeet, language: "it").model.detail == "Detects the language")
        #expect(status(model: turbo, language: "").model.detail == "Detects the language")
        #expect(status(model: turbo, language: "it").model.detail == "Italian")
    }

    @Test func anEmptyTranscriptionIsHidden() {
        #expect(status(lastTranscription: "").lastTranscription == nil)
        #expect(status(lastTranscription: "Ciao").lastTranscription == "Ciao")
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
