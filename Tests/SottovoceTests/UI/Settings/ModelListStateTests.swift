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
}
