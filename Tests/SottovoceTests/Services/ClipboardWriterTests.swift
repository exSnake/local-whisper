import AppKit
import Testing
@testable import Sottovoce

final class ClipboardWriterTests {
    private let pasteboardName = NSPasteboard.Name("sottovoce-tests.\(UUID().uuidString)")
    private let pasteboard: NSPasteboard

    init() {
        pasteboard = NSPasteboard(name: pasteboardName)
    }

    deinit {
        pasteboard.releaseGlobally()
    }

    @Test func writeReplacesThePasteboardContents() throws {
        let name = pasteboardName
        let other = NSPasteboard.PasteboardType("com.sottovoce.tests.other")
        pasteboard.clearContents()
        pasteboard.setString("old", forType: .string)
        pasteboard.setString("rich", forType: other)

        try ClipboardWriter(pasteboard: { NSPasteboard(name: name) }).write("new")

        #expect(pasteboard.string(forType: .string) == "new")
        #expect(pasteboard.string(forType: other) == nil)
    }

    @Test func writeClearsThenSetsTheStringAndReportsARefusal() {
        let board = FakePasteboard(acceptsWrites: false)

        #expect(throws: DeliveryFailure.clipboardRefused) { try ClipboardWriter(pasteboard: { board }).write("text") }

        #expect(board.calls == ["clear", "set text"])
    }

    @Test func writeReportsAnotherWriterTakingTheBoardRightAfterTheString() {
        let board = FakePasteboard(overwrittenAfterEachString: true)

        #expect(throws: DeliveryFailure.clipboardChanged) { try ClipboardWriter(pasteboard: { board }).write("text") }
    }

    @Test func writeReturnsTheChangeCountItLeftOnTheBoard() throws {
        let name = pasteboardName
        let writer = ClipboardWriter(pasteboard: { NSPasteboard(name: name) })

        let written = try writer.write("text")

        #expect(written == pasteboard.changeCount)
        #expect(writer.changeCount == written)
        pasteboard.clearContents()
        #expect(writer.changeCount != written)
    }
}
