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
        pasteboard = NSPasteboard(name: pasteboardName)
        service = Self.makeService(posted: posted, pasteboardName: pasteboardName)
    }

    deinit {
        pasteboard.releaseGlobally()
    }

    /// A service writing the named pasteboard, recording its key events, pauses and waits in `posted`.
    private static func makeService(
        posted: PostedKeyEvents,
        pasteboardName: NSPasteboard.Name,
        clipboard: ClipboardWriter? = nil,
        makeEvent: @escaping @Sendable (CGEventSource?, CGKeyCode, Bool) -> CGEvent? = {
            PostedKeyEvents.layoutFreeEvent(source: $0, keyCode: $1, isDown: $2)
        },
        sleep: (@Sendable (Duration) async throws -> Void)? = nil
    ) -> TextInjectionService {
        TextInjectionService(
            clipboard: clipboard ?? ClipboardWriter(pasteboard: { NSPasteboard(name: pasteboardName) }),
            keys: KeyEventPoster(
                makeEvent: makeEvent,
                post: { posted.record($0, clipboard: NSPasteboard(name: pasteboardName).string(forType: .string)) },
                pause: { posted.recordPause($0) }
            ),
            sleep: sleep ?? { posted.recordWait($0) }
        )
    }

    @Test func pasteModeCopiesTheTextThenSendsCommandV() async throws {
        pasteboard.clearContents()
        pasteboard.setString("previous clipboard", forType: .string)

        try await service.injectText("Ciao, mondo è bello", useSimulateKeypresses: false, isDestinationUnchanged: { true })

        #expect(pasteboard.string(forType: .string) == "Ciao, mondo è bello")
        #expect(posted.all == [
            .init(keyCode: 9, isDown: true, shift: false, command: true, tag: KeyEventPoster.syntheticEventTag),
            .init(keyCode: 9, isDown: false, shift: false, command: true, tag: KeyEventPoster.syntheticEventTag),
        ])
        #expect(posted.clipboardAtEachKeyDown == ["Ciao, mondo è bello"])
    }

    @Test func keypressModeTypesEachCharacterWithShiftWhereNeeded() async throws {
        pasteboard.clearContents()
        pasteboard.setString("untouched", forType: .string)

        try await service.injectText("Hi!", useSimulateKeypresses: true, isDestinationUnchanged: { true })

        #expect(pasteboard.string(forType: .string) == "untouched")
        #expect(posted.all.map(\.keyCode) == [4, 4, 34, 34, 18, 18])
        #expect(posted.all.map(\.isDown) == [true, false, true, false, true, false])
        #expect(posted.all.map(\.shift) == [true, true, false, false, true, true])
        #expect(posted.all.allSatisfy { $0.tag == KeyEventPoster.syntheticEventTag && !$0.command })
    }

    @Test func keypressModeSendsOnlyTheShiftEachCharacterNeeds() async throws {
        let service = Self.makeService(posted: posted, pasteboardName: pasteboardName, makeEvent: { source, keyCode, isDown in
            let event = PostedKeyEvents.layoutFreeEvent(source: source, keyCode: keyCode, isDown: isDown)
            event?.flags = [.maskCommand, .maskShift]
            return event
        })

        try await service.injectText("aè!", useSimulateKeypresses: true, isDestinationUnchanged: { true })

        #expect(posted.all.map(\.command) == Array(repeating: false, count: 6))
        #expect(posted.all.map(\.shift) == [false, false, false, false, true, true])
    }

    @Test func keypressModeMapsWhitespaceToTheirKeys() async throws {
        try await service.injectText(" \n\t", useSimulateKeypresses: true, isDestinationUnchanged: { true })
        #expect(posted.all.filter(\.isDown).map(\.keyCode) == [49, 36, 48])
    }

    @Test(arguments: ["caffè perché", "ok 👍🏽", "こんにちは"])
    func keypressModeTypesEveryCharacterInOrderAsATaggedPair(text: String) async throws {
        try await service.injectText(text, useSimulateKeypresses: true, isDestinationUnchanged: { true })

        let expected = text.flatMap { character -> [PostedKeyEvents.Key] in
            let key = USKeyMap.key(for: character)
            return [true, false].map { isDown in
                PostedKeyEvents.Key(
                    keyCode: Int64(key?.keyCode ?? 0),
                    isDown: isDown,
                    shift: key?.shift ?? false,
                    command: false,
                    tag: KeyEventPoster.syntheticEventTag,
                    text: key == nil ? String(character) : ""
                )
            }
        }
        #expect(posted.all == expected)
    }

    @Test func keypressModeSendsCharactersOutsideTheUSLayoutAsTheirText() async throws {
        try await service.injectText("è€a", useSimulateKeypresses: true, isDestinationUnchanged: { true })

        let downs = posted.all.filter(\.isDown)
        #expect(downs.map(\.keyCode) == [0, 0, 0])
        #expect(downs.map(\.text) == ["è", "€", ""])
    }

    @Test(arguments: [true, false])
    func cancelledTaskInjectsNothing(useSimulateKeypresses: Bool) async {
        pasteboard.clearContents()
        let service = self.service
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            try await service.injectText("hello", useSimulateKeypresses: useSimulateKeypresses, isDestinationUnchanged: { true })
        }

        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(posted.all.isEmpty)
        #expect(pasteboard.string(forType: .string) == nil)
    }

    @Test func cancellingDuringThePasteDelayKeepsTheCopiedTextAndSendsNoKeys() async {
        pasteboard.clearContents()
        pasteboard.setString("previous clipboard", forType: .string)
        let gate = Gate()
        let service = Self.makeService(posted: posted, pasteboardName: pasteboardName, sleep: { _ in await gate.pass() })
        let task = Task {
            try await service.injectText("dictated", useSimulateKeypresses: false, isDestinationUnchanged: { true })
        }
        #expect(await gate.waitForArrival())
        #expect(pasteboard.string(forType: .string) == "dictated")

        task.cancel()
        await gate.open()

        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(pasteboard.string(forType: .string) == "dictated")
        #expect(posted.all.isEmpty)
    }

    @Test(arguments: [true, false])
    func cancellingDuringTheFirstDestinationCheckSendsNothing(useSimulateKeypresses: Bool) async {
        pasteboard.clearContents()
        pasteboard.setString("previous clipboard", forType: .string)
        let service = self.service
        let gate = Gate()
        let task = Task {
            try await service.injectText("dictated", useSimulateKeypresses: useSimulateKeypresses, isDestinationUnchanged: {
                await gate.pass()
                return true
            })
        }
        #expect(await gate.waitForArrival())

        task.cancel()
        await gate.open()

        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(pasteboard.string(forType: .string) == "previous clipboard")
        #expect(posted.all.isEmpty)
    }

    @Test func cancellingDuringTheDestinationCheckBeforeCommandVSendsNoKey() async {
        let service = self.service
        let posted = self.posted
        let gate = Gate()
        let task = Task {
            try await service.injectText("dictated", useSimulateKeypresses: false, isDestinationUnchanged: {
                if !posted.timeline.isEmpty { await gate.pass() }
                return true
            })
        }
        #expect(await gate.waitForArrival())

        task.cancel()
        await gate.open()

        await #expect(throws: CancellationError.self) { try await task.value }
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

        try await service.injectText(text, useSimulateKeypresses: true, isDestinationUnchanged: { true })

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
            try await service.injectText("abc", useSimulateKeypresses: true, isDestinationUnchanged: { true })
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

        try await service.injectText("plain", useSimulateKeypresses: false, isDestinationUnchanged: { true })

        #expect(pasteboard.string(forType: other) == nil)
        #expect(pasteboard.string(forType: .string) == "plain")
    }

    @Test func pasteModeSendsNoKeyWhenTheBoardChangesDuringTheWait() async {
        let gate = Gate()
        let service = Self.makeService(posted: posted, pasteboardName: pasteboardName, sleep: { _ in await gate.pass() })
        let task = Task {
            try await service.injectText("dictated", useSimulateKeypresses: false, isDestinationUnchanged: { true })
        }
        #expect(await gate.waitForArrival())
        pasteboard.clearContents()
        pasteboard.setString("copied meanwhile", forType: .string)
        await gate.open()

        await #expect(throws: DeliveryFailure.clipboardChanged) { try await task.value }
        #expect(posted.all.isEmpty)
        #expect(pasteboard.string(forType: .string) == "copied meanwhile")
    }

    @Test func keypressModeMapsEveryUSLetter() async throws {
        let letters = "abcdefghijklmnopqrstuvwxyz"
        let keyCodes: [Int64] = [0, 11, 8, 2, 14, 3, 5, 4, 34, 38, 40, 37, 46, 45, 31, 35, 12, 15, 1, 17, 32, 9, 13, 7, 16, 6]

        try await service.injectText(letters + letters.uppercased(), useSimulateKeypresses: true, isDestinationUnchanged: { true })

        let downs = posted.all.filter(\.isDown)
        #expect(downs.map(\.keyCode) == keyCodes + keyCodes)
        #expect(downs.map(\.shift) == Array(repeating: false, count: 26) + Array(repeating: true, count: 26))
    }

    @Test func pasteModeWritesTheClipboardWaits100msThenHoldsCommandVFor5ms() async throws {
        try await service.injectText("dictated", useSimulateKeypresses: false, isDestinationUnchanged: { true })

        let tag = KeyEventPoster.syntheticEventTag
        #expect(posted.timeline == [
            .wait(.milliseconds(100)),
            .key(.init(keyCode: 9, isDown: true, shift: false, command: true, tag: tag)),
            .pause(.milliseconds(5)),
            .key(.init(keyCode: 9, isDown: false, shift: false, command: true, tag: tag)),
        ])
    }

    @Test func pasteModeWritesTheClipboardBeforeTheWait() async throws {
        let board = FakePasteboard()
        let posted = self.posted
        let service = Self.makeService(
            posted: posted,
            pasteboardName: pasteboardName,
            clipboard: ClipboardWriter(pasteboard: { board }),
            sleep: { duration in
                #expect(board.calls == ["clear", "set dictated"])
                posted.recordWait(duration)
            }
        )

        try await service.injectText("dictated", useSimulateKeypresses: false, isDestinationUnchanged: { true })

        #expect(posted.timeline.first == .wait(.milliseconds(100)))
    }

    @Test func keypressModeHoldsEachKey2msAndPauses2msAfterIt() async throws {
        try await service.injectText("aB", useSimulateKeypresses: true, isDestinationUnchanged: { true })

        let tag = KeyEventPoster.syntheticEventTag
        #expect(posted.timeline == [
            .key(.init(keyCode: 0, isDown: true, shift: false, command: false, tag: tag)),
            .pause(.milliseconds(2)),
            .key(.init(keyCode: 0, isDown: false, shift: false, command: false, tag: tag)),
            .pause(.milliseconds(2)),
            .key(.init(keyCode: 11, isDown: true, shift: true, command: false, tag: tag)),
            .pause(.milliseconds(2)),
            .key(.init(keyCode: 11, isDown: false, shift: true, command: false, tag: tag)),
            .pause(.milliseconds(2)),
        ])
    }

    @Test func keypressModeHoldsAndPausesAroundATypedCharacterLikeAKey() async throws {
        try await service.injectText("è\n", useSimulateKeypresses: true, isDestinationUnchanged: { true })

        let tag = KeyEventPoster.syntheticEventTag
        #expect(posted.timeline == [
            .key(.init(keyCode: 0, isDown: true, shift: false, command: false, tag: tag, text: "è")),
            .pause(.milliseconds(2)),
            .key(.init(keyCode: 0, isDown: false, shift: false, command: false, tag: tag, text: "è")),
            .pause(.milliseconds(2)),
            .key(.init(keyCode: 36, isDown: true, shift: false, command: false, tag: tag)),
            .pause(.milliseconds(2)),
            .key(.init(keyCode: 36, isDown: false, shift: false, command: false, tag: tag)),
            .pause(.milliseconds(2)),
        ])
    }

    @Test func pasteModeSendsNoKeyWhenTheBoardRefusesTheWrite() async {
        let board = FakePasteboard(acceptsWrites: false)
        let service = Self.makeService(posted: posted, pasteboardName: pasteboardName, clipboard: ClipboardWriter(pasteboard: { board }))

        await #expect(throws: DeliveryFailure.clipboardRefused) {
            try await service.injectText("dictated", useSimulateKeypresses: false, isDestinationUnchanged: { true })
        }

        #expect(board.calls == ["clear", "set dictated"])
        #expect(posted.timeline.isEmpty)
    }

    @Test func pasteModeChecksTheBoardAfterTheWait() async {
        let board = FakePasteboard()
        let service = Self.makeService(
            posted: posted,
            pasteboardName: pasteboardName,
            clipboard: ClipboardWriter(pasteboard: { board }),
            sleep: { _ in board.changeExternally() }
        )

        await #expect(throws: DeliveryFailure.clipboardChanged) {
            try await service.injectText("dictated", useSimulateKeypresses: false, isDestinationUnchanged: { true })
        }
        #expect(posted.all.isEmpty)
    }

    @Test func pasteModeSendsNoKeyWhenAnotherWriterReplacesTheTextRightAfterTheCopy() async {
        let board = FakePasteboard(overwrittenAfterEachString: true)
        let service = Self.makeService(posted: posted, pasteboardName: pasteboardName, clipboard: ClipboardWriter(pasteboard: { board }))

        await #expect(throws: DeliveryFailure.clipboardChanged) {
            try await service.injectText("dictated", useSimulateKeypresses: false, isDestinationUnchanged: { true })
        }
        #expect(posted.all.isEmpty)
    }

    @Test(arguments: [true, false])
    func pasteModeSendsNoKeyWhenAnEventCannotBeBuilt(failingKeyDown: Bool) async throws {
        let service = Self.makeService(posted: posted, pasteboardName: pasteboardName, makeEvent: { source, keyCode, isDown in
            isDown == failingKeyDown ? nil : PostedKeyEvents.layoutFreeEvent(source: source, keyCode: keyCode, isDown: isDown)
        })

        try await service.injectText("dictated", useSimulateKeypresses: false, isDestinationUnchanged: { true })

        #expect(pasteboard.string(forType: .string) == "dictated")
        #expect(posted.timeline == [.wait(.milliseconds(100))])
    }

    @Test(arguments: [true, false])
    func keypressModeSkipsACharacterWhoseEventCannotBeBuilt(failingKeyDown: Bool) async throws {
        let service = Self.makeService(posted: posted, pasteboardName: pasteboardName, makeEvent: { source, keyCode, isDown in
            keyCode == 11 && isDown == failingKeyDown ? nil : PostedKeyEvents.layoutFreeEvent(source: source, keyCode: keyCode, isDown: isDown)
        })

        try await service.injectText("abc", useSimulateKeypresses: true, isDestinationUnchanged: { true })

        #expect(posted.all.map(\.keyCode) == [0, 0, 8, 8])
        #expect(posted.timeline.filter { if case .pause = $0 { true } else { false } }.count == 4)
    }

    @Test func pasteModeLeavesTheBoardAloneWhenTheDestinationAlreadyChanged() async {
        pasteboard.clearContents()
        pasteboard.setString("previous clipboard", forType: .string)

        await #expect(throws: DeliveryFailure.destinationChanged) {
            try await service.injectText("dictated", useSimulateKeypresses: false, isDestinationUnchanged: { false })
        }

        #expect(pasteboard.string(forType: .string) == "previous clipboard")
        #expect(posted.timeline.isEmpty)
    }

    @Test func pasteModeSendsNoKeyWhenTheDestinationChangesDuringTheWait() async {
        let posted = self.posted

        await #expect(throws: DeliveryFailure.destinationChanged) {
            try await service.injectText("dictated", useSimulateKeypresses: false, isDestinationUnchanged: { posted.timeline.isEmpty })
        }

        #expect(pasteboard.string(forType: .string) == "dictated")
        #expect(posted.timeline == [.wait(.milliseconds(100))])
    }

    @Test func typingStopsBetweenCharactersWhenTheDestinationChanges() async {
        let posted = self.posted

        await #expect(throws: DeliveryFailure.destinationChanged) {
            try await service.injectText("abc", useSimulateKeypresses: true, isDestinationUnchanged: { posted.all.count < 4 })
        }

        #expect(posted.all.map(\.keyCode) == [0, 0, 11, 11])
        #expect(posted.all.map(\.isDown) == [true, false, true, false])
    }
}
