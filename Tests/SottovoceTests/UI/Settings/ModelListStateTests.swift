import Testing
@testable import Sottovoce

struct ModelListStateTests {
    private let turbo = ModelOption.all[0]
    private let parakeet = ModelOption.all[1]
    private let large = ModelOption.all[3]

    private func state(selected: ModelOption, loaded: ModelOption?, progress: Double = 0, current: ModelOption? = nil) -> ModelListState {
        ModelListState(
            catalog: ModelOption.all,
            selectedID: selected.id,
            loadedID: loaded?.id,
            isModelLoaded: loaded != nil,
            loadProgress: progress,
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
        let list = state(selected: large, loaded: nil, progress: 0.347)
        #expect(row(large, in: list).status == .loading(percent: 34))
    }

    @Test func withoutAModelInMemoryOrALoadNoRowHasAStatus() {
        let list = state(selected: turbo, loaded: nil)
        #expect(list.rows.allSatisfy { $0.status == .none })
        #expect(row(turbo, in: list).isSelected)
    }

    @Test func finishedOrUnstartedProgressIsNoLoad() {
        #expect(row(large, in: state(selected: large, loaded: nil, progress: 1)).status == .none)
        #expect(row(large, in: state(selected: large, loaded: nil, progress: 0)).status == .none)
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
            loadProgress: 0,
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
            loadProgress: 0.4,
            pendingID: parakeet.id,
            current: parakeet
        )

        #expect(row(parakeet, in: list).status == .pending)
        #expect(list.rows.filter { $0.status != .none }.count == 1)
    }

    @Test func aFailedLoadIsTheNoticeUnderTheList() {
        let failure = ModelLoadFailure(modelName: large.name, fallbackName: turbo.name)
        let list = ModelListState(
            catalog: ModelOption.all,
            selectedID: large.id,
            loadedID: nil,
            isModelLoaded: false,
            loadProgress: 0,
            current: large,
            notice: .failed(failure)
        )

        #expect(list.notice?.text == "Could not load Whisper Large v3 or Whisper Large v3 Turbo.")
        #expect(list.rows.allSatisfy { $0.status == .none })
    }
}
