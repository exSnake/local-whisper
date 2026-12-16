import AppKit
import Testing
@testable import Sottovoce

@Suite(.timeLimit(.minutes(1)))
final class TextInjectionServiceTests {
    private let pasteboardName = NSPasteboard.Name("sottovoce-tests.\(UUID().uuidString)")
    private let pasteboard: NSPasteboard
    private let posted = PostedKeyEvents()
    private let service: TextInjectionService

    init() {
        let posted = self.posted
        let name = pasteboardName
        pasteboard = NSPasteboard(name: name)
        service = TextInjectionService(pasteboard: NSPasteboard(name: name), postEvent: { event in
            posted.record(event, clipboard: NSPasteboard(name: name).string(forType: .string))
        })
    }

    deinit {
        pasteboard.releaseGlobally()
    }

    @Test func syntheticEventTag() {
        #expect(TextInjectionService.syntheticEventTag == 0x4C57_5350)
    }

    @Test(arguments: [true, false])
    func pasteModeCopiesTheTextThenSendsCommandV(useClipboardFallback: Bool) async throws {
        pasteboard.clearContents()
        pasteboard.setString("previous clipboard", forType: .string)

        try await service.injectText("Ciao, mondo è bello", useClipboardFallback: useClipboardFallback, useSimulateKeypresses: false)

        #expect(pasteboard.string(forType: .string) == "Ciao, mondo è bello")
        #expect(posted.all == [
            .init(keyCode: 9, isDown: true, shift: false, command: true, tag: TextInjectionService.syntheticEventTag),
            .init(keyCode: 9, isDown: false, shift: false, command: true, tag: TextInjectionService.syntheticEventTag),
        ])
        #expect(posted.clipboardAtEachKeyDown == ["Ciao, mondo è bello"])
    }

    @Test func keypressModeTypesEachCharacterWithShiftWhereNeeded() async throws {
        pasteboard.clearContents()
        pasteboard.setString("untouched", forType: .string)

        try await service.injectText("Hi!", useClipboardFallback: true, useSimulateKeypresses: true)

        #expect(pasteboard.string(forType: .string) == "untouched")
        #expect(posted.all.map(\.keyCode) == [4, 4, 34, 34, 18, 18])
        #expect(posted.all.map(\.isDown) == [true, false, true, false, true, false])
        #expect(posted.all.map(\.shift) == [true, true, false, false, true, true])
        #expect(posted.all.allSatisfy { $0.tag == TextInjectionService.syntheticEventTag && !$0.command })
    }

    @Test func keypressModeMapsWhitespaceToTheirKeys() async throws {
        try await service.injectText(" \n\t", useClipboardFallback: true, useSimulateKeypresses: true)
        #expect(posted.all.filter(\.isDown).map(\.keyCode) == [49, 36, 48])
    }

    @Test func keypressModeSkipsCharactersOutsideTheUSLayout() async throws {
        try await service.injectText("è€a", useClipboardFallback: true, useSimulateKeypresses: true)
        #expect(posted.all.filter(\.isDown).map(\.keyCode) == [0])
    }

    @Test(arguments: [true, false])
    func cancelledTaskInjectsNothing(useSimulateKeypresses: Bool) async {
        pasteboard.clearContents()
        let service = self.service
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            try await service.injectText("hello", useClipboardFallback: true, useSimulateKeypresses: useSimulateKeypresses)
        }

        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(posted.all.isEmpty)
        #expect(pasteboard.string(forType: .string) == nil)
    }

    @Test func copyToClipboardReplacesThePasteboardContents() async {
        pasteboard.clearContents()
        pasteboard.setString("old", forType: .string)
        await service.copyToClipboard("new")
        #expect(pasteboard.string(forType: .string) == "new")
    }

    @Test func cancellingDuringThePasteDelayKeepsTheCopiedTextAndSendsNoKeys() async {
        pasteboard.clearContents()
        pasteboard.setString("previous clipboard", forType: .string)
        let gate = Gate()
        let posted = self.posted
        let service = TextInjectionService(
            pasteboard: NSPasteboard(name: pasteboardName),
            postEvent: { posted.record($0, clipboard: nil) },
            waitBeforePaste: { await gate.pass() }
        )
        let task = Task {
            try await service.injectText("dictated", useClipboardFallback: true, useSimulateKeypresses: false)
        }
        #expect(await gate.waitForArrival())
        #expect(pasteboard.string(forType: .string) == "dictated")

        task.cancel()
        await gate.open()

        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(pasteboard.string(forType: .string) == "dictated")
        #expect(posted.all.isEmpty)
    }

    @Test func keypressModeTypesUSPunctuationPairsWithShiftOnBothEvents() async throws {
        let pairs: [(unshifted: Character, shifted: Character, keyCode: Int64)] = [
            ("-", "_", 27), ("=", "+", 24), ("[", "{", 33), ("]", "}", 30), ("\\", "|", 42),
            (";", ":", 41), ("'", "\"", 39), (",", "<", 43), (".", ">", 47), ("/", "?", 44), ("`", "~", 50),
            ("1", "!", 18), ("2", "@", 19), ("3", "#", 20), ("4", "$", 21), ("5", "%", 23),
            ("6", "^", 22), ("7", "&", 26), ("8", "*", 28), ("9", "(", 25), ("0", ")", 29),
        ]
        let text = String(pairs.flatMap { [$0.unshifted, $0.shifted] })

        try await service.injectText(text, useClipboardFallback: true, useSimulateKeypresses: true)

        let expected = pairs.flatMap { pair in
            [(pair.keyCode, true, false), (pair.keyCode, false, false), (pair.keyCode, true, true), (pair.keyCode, false, true)]
        }
        #expect(posted.all.map(\.keyCode) == expected.map(\.0))
        #expect(posted.all.map(\.isDown) == expected.map(\.1))
        #expect(posted.all.map(\.shift) == expected.map(\.2))
    }

    @Test func cancellingWhileTypingReleasesTheKeyDownAndStops() async {
        let service = self.service
        let box = TaskBox()
        let held = Gate()
        posted.whenKeyGoesDown { box.cancel() }
        let task = Task {
            await held.pass()
            try await service.injectText("abc", useClipboardFallback: true, useSimulateKeypresses: true)
        }
        box.hold(task)
        await held.open()

        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(posted.all.map(\.keyCode) == [0, 0])
        #expect(posted.all.map(\.isDown) == [true, false])
    }
}
