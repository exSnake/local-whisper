import Testing
@testable import Sottovoce

struct ModelListStateTests {
    private let turbo = ModelOption.option(ModelOption.whisperTurboID)
    private let parakeet = ModelOption.option(ModelOption.parakeetUltraID)
    private let large = ModelOption.option("openai_whisper-large-v3-v20240930_626MB")

    private func state(selected: ModelOption, loaded: ModelOption?, phase: ModelLoadPhase = .idle, current: ModelOption? = nil) -> ModelListState {
        ModelListState(
            catalog: ModelOption.all,
            selectedID: selected.id,
            loadedID: loaded?.id,
            isModelLoaded: loaded != nil,
            loadPhase: phase,
            current: current ?? loaded ?? selected
        )
    }

    private func row(_ option: ModelOption, in state: ModelListState) -> ModelListState.Row {
        state.rows.first { $0.id == option.id }!
    }

    @Test func listsEveryModelWithItsDisplayNameInCatalogOrder() {
        let list = state(selected: turbo, loaded: turbo)
        #expect(list.rows.map(\.name) == ModelOption.all.map(\.name))
    }

    @Test func savedModelInMemoryIsSelectedAndLoaded() {
        let list = state(selected: turbo, loaded: turbo)
        #expect(row(turbo, in: list).isSelected)
        #expect(row(turbo, in: list).status == .loaded)
        #expect(list.rows.filter { $0.status != .none }.count == 1)
    }

    @Test func afterAFallbackTheSavedRowIsSelectedAndTheDefaultRowIsLoaded() {
        let list = state(selected: large, loaded: turbo)
        #expect(row(large, in: list).isSelected)
        #expect(row(large, in: list).status == .none)
        #expect(!row(turbo, in: list).isSelected)
        #expect(row(turbo, in: list).status == .loaded)
    }

    @Test func savedModelLoadingShowsWholePercentDone() {
        let list = state(selected: large, loaded: nil, phase: .downloading(large, progress: 0.347))
        #expect(row(large, in: list).status == .downloading(percent: 34))
    }

    @Test func aLoadWithoutADownloadSaysLoadingWithoutAPercent() {
        let list = state(selected: large, loaded: nil, phase: .loading(large))
        #expect(row(large, in: list).status == .loading)
        #expect(list.rows.filter { $0.status != .none }.count == 1)
    }

    @Test func withoutAModelInMemoryOrALoadNoRowHasAStatus() {
        let list = state(selected: turbo, loaded: nil)
        #expect(list.rows.allSatisfy { $0.status == .none })
        #expect(row(turbo, in: list).isSelected)
    }

    @Test func finishedOrUnstartedProgressIsNoLoad() {
        #expect(row(large, in: state(selected: large, loaded: nil, phase: .idle)).status == .none)
    }

    @Test func modelThatDetectsTheLanguageDisablesThePickerWithANote() {
        let list = state(selected: parakeet, loaded: parakeet)
        #expect(!list.acceptsLanguageChoice)
        #expect(list.languageNote == "Parakeet Ultra detects the language of each recording.")
    }

    @Test func whisperModelAcceptsALanguageChoice() {
        let list = state(selected: turbo, loaded: turbo)
        #expect(list.acceptsLanguageChoice)
        #expect(list.languageNote == nil)
    }

    @Test func aSelectionWaitingForTheDictationSaysItLoadsNextWhileTheModelInMemoryStaysLoaded() {
        let notice = ModelNotice.pending(modelName: parakeet.name, afterDictation: true)
        let list = ModelListState(
            catalog: ModelOption.all,
            selectedID: parakeet.id,
            loadedID: turbo.id,
            isModelLoaded: true,
            pendingID: parakeet.id,
            current: turbo,
            notice: notice
        )

        #expect(row(parakeet, in: list).isSelected)
        #expect(row(parakeet, in: list).status == .pending)
        #expect(row(turbo, in: list).status == .loaded)
        #expect(list.notice == notice)
    }

    @Test func aSelectionWaitingForTheLaunchLoadDoesNotTakeItsProgress() {
        let list = ModelListState(
            catalog: ModelOption.all,
            selectedID: parakeet.id,
            loadedID: nil,
            isModelLoaded: false,
            loadPhase: .downloading(turbo, progress: 0.4),
            pendingID: parakeet.id,
            current: parakeet
        )

        #expect(row(parakeet, in: list).status == .pending)
        #expect(row(turbo, in: list).status == .downloading(percent: 40))
    }

    @Test func aFailedLoadIsTheNoticeUnderTheList() {
        let failure = ModelLoadFailure(modelName: large.name, fallbackName: turbo.name)
        let list = ModelListState(
            catalog: ModelOption.all,
            selectedID: large.id,
            loadedID: nil,
            isModelLoaded: false,
            current: large,
            notice: .failed(failure)
        )

        #expect(list.notice?.text == "Could not load Whisper Large v3 or Whisper Large v3 Turbo.")
        #expect(list.rows.allSatisfy { $0.status == .none })
    }
}
