import Testing
@testable import Sottovoce

struct ModelNoticeTests {
    private let failure = ModelLoadFailure(modelName: "Parakeet Ultra", fallbackName: "Whisper Large v3 Turbo")

    @Test func noWaitAndNoFailureIsNoNotice() {
        #expect(ModelNotice(pendingID: nil, catalog: ModelOption.all, dictationIsBusy: true, loadFailure: nil) == nil)
    }

    @Test func aSelectionHeldByADictationNamesTheModelAndWhenItLoads() {
        let notice = ModelNotice(pendingID: ModelOption.parakeetUltraID, catalog: ModelOption.all, dictationIsBusy: true, loadFailure: nil)

        #expect(notice?.text == "Parakeet Ultra loads when the dictation ends.")
        #expect(notice?.needsAttention == false)
    }

    @Test func aSelectionHeldByALoadWaitsForTheCurrentModel() {
        let notice = ModelNotice(pendingID: ModelOption.parakeetUltraID, catalog: ModelOption.all, dictationIsBusy: false, loadFailure: nil)

        #expect(notice?.text == "Parakeet Ultra loads after the current model.")
    }

    @Test func aFailedLoadUsesTheFailureMessageAndNeedsAttention() {
        let notice = ModelNotice(pendingID: nil, catalog: ModelOption.all, dictationIsBusy: false, loadFailure: failure)

        #expect(notice?.text == failure.message)
        #expect(notice?.needsAttention == true)
    }

    @Test func aWaitingSelectionIsShownBeforeAFailure() {
        let notice = ModelNotice(pendingID: ModelOption.parakeetUltraID, catalog: ModelOption.all, dictationIsBusy: false, loadFailure: failure)

        #expect(notice == .pending(modelName: "Parakeet Ultra", afterDictation: false))
    }
}
