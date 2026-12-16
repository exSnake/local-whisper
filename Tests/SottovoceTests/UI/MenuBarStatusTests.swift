import AppKit
import Testing
@testable import Sottovoce

struct MenuBarStatusTests {
    private let turbo = ModelOption.option(ModelOption.whisperTurboID)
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

    @Test func theAccessibilityRowAndStatusUseTheNameSystemSettingsShows() {
        let before = MenuBarStatus.fixture(accessibilityGranted: false, accessibilityName: .accessibility)
        let renamed = MenuBarStatus.fixture(accessibilityGranted: false, accessibilityName: .deviceControlAndDataAccess)

        #expect(before.statusLine == "Needs Accessibility access")
        #expect(before.accessibilityTitle == "Accessibility")
        #expect(renamed.statusLine == "Needs Device Control and Data Access")
        #expect(renamed.accessibilityTitle == "Device Control and Data Access")
        #expect(renamed.accessibilityLabel == "Sottovoce, Needs Device Control and Data Access")
    }

    @Test func aShortcutWaitingForARelaunchAsksForIt() {
        let restart = MenuBarStatus.fixture(needsRelaunch: true)

        #expect(restart.statusLine == "Needs a restart")
        #expect(restart.tone == .attention)
        #expect(restart.block == .none)
        #expect(restart.showsPermissions)
        #expect(restart.needsRelaunch)
    }

    @Test func aMissingAccessibilityPermissionAsksForTheGrantBeforeARelaunch() {
        let missing = MenuBarStatus.fixture(accessibilityGranted: false)

        #expect(missing.statusLine == "Needs Accessibility access")
        #expect(!missing.needsRelaunch)
    }

    @MainActor
    @Test func theLiveStatusDropsTheLastErrorOnceTheSessionIsIdle() {
        let store = IsolatedDefaults()
        let preferences = Preferences(defaults: store.defaults)
        let permissions = PermissionsService(microphoneStatus: { .authorized }, requestMicrophoneAccess: { true }, isAccessibilityTrusted: { true })
        permissions.recheck()
        let recovery = PermissionRecovery(permissions: permissions, isModelMissing: { false }, loadModel: {}, isShortcutActive: { true }, startShortcut: { true })
        let session = DictationSession()
        let models = ModelController(engine: FakeTranscriptionEngine(log: CallLog()), preferences: preferences, dictation: session, catalog: ModelOption.all, report: { _ in })
        session.errorMessage = "Too short to transcribe"
        session.state = .error("Too short to transcribe")
        #expect(MenuBarStatus(session: session, models: models, preferences: preferences, permissions: permissions, recovery: recovery, accessibilityName: .accessibility).block == .error("Too short to transcribe"))

        session.state = .idle
        let idle = MenuBarStatus(session: session, models: models, preferences: preferences, permissions: permissions, recovery: recovery, accessibilityName: .accessibility)

        #expect(idle.block != .error("Too short to transcribe"))
        #expect(idle.statusLine != "Last dictation failed")
        #expect(idle.sessionNotice == nil)
    }

    @MainActor
    @Test func theLiveStatusReadsTheDeliveryFailureAndTheWaitingSelection() {
        let store = IsolatedDefaults()
        let preferences = Preferences(defaults: store.defaults)
        let permissions = PermissionsService(microphoneStatus: { .authorized }, requestMicrophoneAccess: { true }, isAccessibilityTrusted: { true })
        permissions.recheck()
        let recovery = PermissionRecovery(permissions: permissions, isModelMissing: { false }, loadModel: {}, isShortcutActive: { true }, startShortcut: { true })
        let session = DictationSession()
        let models = ModelController(engine: FakeTranscriptionEngine(log: CallLog()), preferences: preferences, dictation: session, catalog: ModelOption.all, report: { _ in })
        session.lastTranscription = "Ciao"
        session.deliveryFailure = .clipboardRefused

        let status = MenuBarStatus(session: session, models: models, preferences: preferences, permissions: permissions, recovery: recovery, accessibilityName: .accessibility)

        #expect(status.statusLine == "Text kept back")
        #expect(status.sessionNotice == "The clipboard refused the text. Copy it from Last transcription.")
        #expect(status.lastTranscription == "Ciao")
        #expect(status.model.notice == nil)
    }

    @MainActor
    @Test func theLiveStatusShowsAFailedLaunchLoadAsNoModel() async {
        let store = IsolatedDefaults()
        let preferences = Preferences(defaults: store.defaults)
        let permissions = PermissionsService(microphoneStatus: { .authorized }, requestMicrophoneAccess: { true }, isAccessibilityTrusted: { true })
        permissions.recheck()
        let recovery = PermissionRecovery(permissions: permissions, isModelMissing: { false }, loadModel: {}, isShortcutActive: { true }, startShortcut: { true })
        let session = DictationSession()
        let engine = FakeTranscriptionEngine(log: CallLog())
        await engine.setModelLoaded(false)
        await engine.failLoads(of: ModelOption.parakeetUltraID)
        let models = ModelController(engine: engine, preferences: preferences, dictation: session, catalog: ModelOption.all, report: { _ in })
        await models.loadAtLaunch(microphoneGranted: true)

        let status = MenuBarStatus(session: session, models: models, preferences: preferences, permissions: permissions, recovery: recovery, accessibilityName: .accessibility)

        #expect(status.statusLine == "No model loaded")
        #expect(status.tone == .attention)
        #expect(status.model.notice?.needsAttention == true)
    }

    @MainActor
    @Test func theLiveStatusPromisesNoSecondLoadOfTheModelBeingLoaded() async {
        let store = IsolatedDefaults()
        let preferences = Preferences(defaults: store.defaults)
        let permissions = PermissionsService(microphoneStatus: { .authorized }, requestMicrophoneAccess: { true }, isAccessibilityTrusted: { true })
        permissions.recheck()
        let recovery = PermissionRecovery(permissions: permissions, isModelMissing: { false }, loadModel: {}, isShortcutActive: { true }, startShortcut: { true })
        let session = DictationSession()
        let engine = FakeTranscriptionEngine(log: CallLog())
        await engine.setModelLoaded(false)
        let gate = Gate()
        await engine.holdLoads(at: gate)
        let models = ModelController(engine: engine, preferences: preferences, dictation: session, catalog: ModelOption.all, report: { _ in })
        let launch = Task { await models.loadAtLaunch(microphoneGranted: true) }
        #expect(await gate.waitForArrival())
        models.select("openai_whisper-small_216MB")
        models.select(ModelOption.parakeetUltraID)

        let status = MenuBarStatus(session: session, models: models, preferences: preferences, permissions: permissions, recovery: recovery, accessibilityName: .accessibility)

        #expect(status.model.notice == nil)
        #expect(status.model.title == "Loading Parakeet Ultra")
        await gate.open()
        await launch.value
    }

    @MainActor
    @Test func theLiveStatusNamesASelectionHeldByTheDictation() {
        let store = IsolatedDefaults()
        let preferences = Preferences(defaults: store.defaults)
        let permissions = PermissionsService(microphoneStatus: { .authorized }, requestMicrophoneAccess: { true }, isAccessibilityTrusted: { true })
        permissions.recheck()
        let recovery = PermissionRecovery(permissions: permissions, isModelMissing: { false }, loadModel: {}, isShortcutActive: { true }, startShortcut: { true })
        let session = DictationSession()
        let models = ModelController(engine: FakeTranscriptionEngine(log: CallLog()), preferences: preferences, dictation: session, catalog: ModelOption.all, report: { _ in })
        session.state = .recording
        models.select(ModelOption.parakeetUltraID)

        let status = MenuBarStatus(session: session, models: models, preferences: preferences, permissions: permissions, recovery: recovery, accessibilityName: .accessibility)

        #expect(status.model.notice == .pending(modelName: "Parakeet Ultra", afterDictation: true))
        #expect(status.tone == .recording)
    }

    @Test func aDownloadShowsItsProgress() {
        let downloading = MenuBarStatus.fixture(isModelLoaded: false, loadPhase: .downloading(ModelOption.option(ModelOption.whisperTurboID), progress: 0.339))

        #expect(downloading.statusLine == "Downloading model")
        #expect(downloading.tone == .busy)
        #expect(downloading.model == .init(title: "Whisper Large v3 Turbo", detail: "33%", mark: .progress(0.339), notice: nil))
    }

    @Test func aLoadWithoutProgressSaysItIsLoading() {
        let loading = MenuBarStatus.fixture(isModelLoaded: false)

        #expect(loading.statusLine == "Loading model")
        #expect(loading.model.title == "Loading Whisper Large v3 Turbo")
    }

    @Test func aLoadFromDiskShowsNoDownloadAndNoPercent() {
        let loading = MenuBarStatus.fixture(isModelLoaded: false, loadPhase: .loading(turbo))

        #expect(loading.statusLine == "Loading model")
        #expect(loading.tone == .busy)
        #expect(loading.model == .init(title: "Loading Whisper Large v3 Turbo", detail: nil, mark: .none, notice: nil))
    }

    @Test func theModelRowNamesTheModelBeingLoadedWhileAnotherWaits() {
        let pending = ModelNotice.pending(modelName: parakeet.name, afterDictation: false)
        let status = MenuBarStatus.fixture(model: parakeet, isModelLoaded: false, loadPhase: .downloading(turbo, progress: 0.2), modelNotice: pending)

        #expect(status.statusLine == "Downloading model")
        #expect(status.model == .init(title: "Whisper Large v3 Turbo", detail: "20%", mark: .progress(0.2), notice: pending))
    }

    @Test func aFailedLoadShowsTheModelControllerMessage() {
        let failure = ModelLoadFailure(modelName: "Parakeet Ultra", fallbackName: "Whisper Large v3 Turbo")
        let failed = MenuBarStatus.fixture(isModelLoaded: false, modelNotice: .failed(failure))

        #expect(failed.statusLine == "No model loaded")
        #expect(failed.tone == .attention)
        #expect(failed.model == .init(title: "No model loaded", detail: nil, mark: .none, notice: .failed(failure)))
        #expect(failed.model.notice?.text == "Could not load Parakeet Ultra or Whisper Large v3 Turbo.")
    }

    @Test func aLoadedModelKeepsAModelNotice() {
        let deferred = MenuBarStatus.fixture(state: .recording, modelNotice: .pending(modelName: "Parakeet Ultra", afterDictation: true))

        #expect(deferred.model.mark == .loaded)
        #expect(deferred.model.notice?.text == "Parakeet Ultra loads when the dictation ends.")
    }

    @Test func aPendingModelIsNoAttentionState() {
        let pending = MenuBarStatus.fixture(modelNotice: .pending(modelName: "Parakeet Ultra", afterDictation: false))

        #expect(pending.statusLine == "Ready")
        #expect(pending.tone == .ready)
        #expect(pending.model.notice?.needsAttention == false)
        #expect(pending.model.notice?.text == "Parakeet Ultra loads after the current model.")
    }

    @Test func aSelectionWaitingForTheLaunchLoadKeepsTheLoadingRow() {
        let loading = MenuBarStatus.fixture(isModelLoaded: false, modelNotice: .pending(modelName: "Parakeet Ultra", afterDictation: false))

        #expect(loading.statusLine == "Loading model")
        #expect(loading.model.title == "Loading Whisper Large v3 Turbo")
        #expect(loading.model.notice == .pending(modelName: "Parakeet Ultra", afterDictation: false))
    }

    @Test func noDeliveryFailureLeavesNoSessionNotice() {
        #expect(MenuBarStatus.fixture().sessionNotice == nil)
        #expect(MenuBarStatus.fixture(state: .error("Too short to transcribe")).sessionNotice == nil)
    }

    @Test(arguments: [DeliveryFailure.clipboardRefused, .clipboardChanged, .destinationChanged])
    func aDeliveryFailureShowsWhereTheTextIsWhileItsErrorShows(_ failure: DeliveryFailure) {
        let status = MenuBarStatus.fixture(state: .error(failure.localizedDescription), lastTranscription: "Ciao", deliveryFailure: failure)

        #expect(status.statusLine == "Text kept back")
        #expect(status.tone == .attention)
        #expect(status.block == .error(failure.localizedDescription))
        #expect(status.sessionNotice == "Copy it from Last transcription.")
        #expect(status.lastTranscription == "Ciao")
    }

    @Test func aDeliveryFailureStaysAfterTheErrorFallsBackToIdle() {
        let status = MenuBarStatus.fixture(lastTranscription: "Ciao", deliveryFailure: .destinationChanged)

        #expect(status.statusLine == "Text kept back")
        #expect(status.tone == .attention)
        #expect(status.block == .none)
        #expect(status.sessionNotice == "Focus moved before the text arrived. Copy it from Last transcription.")
        #expect(status.lastTranscription == "Ciao")
        #expect(GlyphAppearance(tone: status.tone).tint == .systemOrange)
    }

    @Test func eachDeliveryFailureSaysWhatHappenedOnce() {
        let notices = [DeliveryFailure.clipboardRefused, .clipboardChanged, .destinationChanged]
            .map { MenuBarStatus.fixture(deliveryFailure: $0).sessionNotice }

        #expect(notices == [
            "The clipboard refused the text. Copy it from Last transcription.",
            "The clipboard changed before pasting. Copy it from Last transcription.",
            "Focus moved before the text arrived. Copy it from Last transcription.",
        ])
    }

    @Test func anotherErrorKeepsItsOwnStatusOverAnEarlierDeliveryFailure() {
        let status = MenuBarStatus.fixture(state: .error("The model is still loading."), deliveryFailure: .clipboardChanged)

        #expect(status.statusLine == "Last dictation failed")
        #expect(status.block == .error("The model is still loading."))
        #expect(status.sessionNotice == nil)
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
