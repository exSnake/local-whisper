import Testing
@testable import Sottovoce

struct CopyFeedbackTests {
    @Test func anAcceptedWriteSaysCopied() {
        let board = FakePasteboard()
        let feedback = CopyFeedback(writing: "Ciao", to: ClipboardWriter(pasteboard: { board }))

        #expect(feedback == .copied)
        #expect(feedback.text == "Copied")
        #expect(!feedback.needsAttention)
    }

    @Test func aRefusedWriteSaysTheCopyFailed() {
        let board = FakePasteboard(acceptsWrites: false)
        let feedback = CopyFeedback(writing: "Ciao", to: ClipboardWriter(pasteboard: { board }))

        #expect(feedback == .failed)
        #expect(feedback.text == "Could not copy")
        #expect(feedback.needsAttention)
    }

    @Test func aBoardTakenDuringTheWriteSaysTheCopyFailed() {
        let board = FakePasteboard(overwrittenAfterEachString: true)
        let feedback = CopyFeedback(writing: "Ciao", to: ClipboardWriter(pasteboard: { board }))

        #expect(feedback == .failed)
    }
}
