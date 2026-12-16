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

    @Test func pasteModeCopiesTheTextThenSendsCommandV() async throws {
        pasteboard.clearContents()
        pasteboard.setString("previous clipboard", forType: .string)

        try await service.injectText("Ciao, mondo è bello", useSimulateKeypresses: false)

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

        try await service.injectText("Hi!", useSimulateKeypresses: true)

        #expect(pasteboard.string(forType: .string) == "untouched")
        #expect(posted.all.map(\.keyCode) == [4, 4, 34, 34, 18, 18])
        #expect(posted.all.map(\.isDown) == [true, false, true, false, true, false])
        #expect(posted.all.map(\.shift) == [true, true, false, false, true, true])
        #expect(posted.all.allSatisfy { $0.tag == TextInjectionService.syntheticEventTag && !$0.command })
    }

    @Test func keypressModeMapsWhitespaceToTheirKeys() async throws {
        try await service.injectText(" \n\t", useSimulateKeypresses: true)
        #expect(posted.all.filter(\.isDown).map(\.keyCode) == [49, 36, 48])
    }

    @Test func keypressModeSkipsCharactersOutsideTheUSLayout() async throws {
        try await service.injectText("è€a", useSimulateKeypresses: true)
        #expect(posted.all.filter(\.isDown).map(\.keyCode) == [0])
    }

    @Test(arguments: [true, false])
    func cancelledTaskInjectsNothing(useSimulateKeypresses: Bool) async {
        pasteboard.clearContents()
        let service = self.service
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            try await service.injectText("hello", useSimulateKeypresses: useSimulateKeypresses)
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
            try await service.injectText("dictated", useSimulateKeypresses: false)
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

        try await service.injectText(text, useSimulateKeypresses: true)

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
            try await service.injectText("abc", useSimulateKeypresses: true)
        }
        box.hold(task)
        await held.open()

        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(posted.all.map(\.keyCode) == [0, 0])
        #expect(posted.all.map(\.isDown) == [true, false])
    }

    @Test func pasteModeClearsEveryOtherTypeBeforeWriting() async throws {
        let other = NSPasteboard.PasteboardType("com.sottovoce.tests.other")
        pasteboard.clearContents()
        pasteboard.setString("rich", forType: other)

        try await service.injectText("plain", useSimulateKeypresses: false)

        #expect(pasteboard.string(forType: other) == nil)
        #expect(pasteboard.string(forType: .string) == "plain")
    }

    @Test func pasteModeSendsCommandVEvenWhenTheBoardChangesDuringTheWait() async throws {
        let gate = Gate()
        let posted = self.posted
        let name = pasteboardName
        let service = TextInjectionService(
            pasteboard: NSPasteboard(name: name),
            postEvent: { posted.record($0, clipboard: NSPasteboard(name: name).string(forType: .string)) },
            waitBeforePaste: { await gate.pass() }
        )
        let task = Task {
            try await service.injectText("dictated", useSimulateKeypresses: false)
        }
        #expect(await gate.waitForArrival())
        pasteboard.clearContents()
        pasteboard.setString("copied meanwhile", forType: .string)
        await gate.open()

        try await task.value
        #expect(posted.all.map(\.keyCode) == [9, 9])
        #expect(posted.clipboardAtEachKeyDown == ["copied meanwhile"])
    }

    @Test func keypressModeMapsEveryUSLetter() async throws {
        let letters = "abcdefghijklmnopqrstuvwxyz"
        let keyCodes: [Int64] = [0, 11, 8, 2, 14, 3, 5, 4, 34, 38, 40, 37, 46, 45, 31, 35, 12, 15, 1, 17, 32, 9, 13, 7, 16, 6]

        try await service.injectText(letters + letters.uppercased(), useSimulateKeypresses: true)

        let downs = posted.all.filter(\.isDown)
        #expect(downs.map(\.keyCode) == keyCodes + keyCodes)
        #expect(downs.map(\.shift) == Array(repeating: false, count: 26) + Array(repeating: true, count: 26))
    }

    @Test func keypressModeWithNoMappedCharacterSendsNothingAndReturns() async throws {
        try await service.injectText("日本語", useSimulateKeypresses: true)
        #expect(posted.all.isEmpty)
    }
}
