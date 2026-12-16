import CoreGraphics
import Testing
@testable import Sottovoce

struct KeyEventPosterTests {
    private let posted = PostedKeyEvents()

    private func makePoster(
        makeEvent: @escaping @Sendable (CGEventSource?, CGKeyCode, Bool) -> CGEvent? = {
            PostedKeyEvents.layoutFreeEvent(source: $0, keyCode: $1, isDown: $2)
        }
    ) -> KeyEventPoster {
        let posted = self.posted
        return KeyEventPoster(
            makeEvent: makeEvent,
            post: { posted.record($0, clipboard: nil) },
            pause: { posted.recordPause($0) }
        )
    }

    @Test func syntheticEventTag() {
        #expect(KeyEventPoster.syntheticEventTag == 0x4C57_5350)
    }

    @Test func pressPostsATaggedDownThenUpWithTheFlagsHoldAndSettle() throws {
        try makePoster().press(9, flags: .maskCommand, source: nil, hold: .milliseconds(5), settle: .milliseconds(2))

        let tag = KeyEventPoster.syntheticEventTag
        #expect(posted.timeline == [
            .key(.init(keyCode: 9, isDown: true, shift: false, command: true, tag: tag)),
            .pause(.milliseconds(5)),
            .key(.init(keyCode: 9, isDown: false, shift: false, command: true, tag: tag)),
            .pause(.milliseconds(2)),
        ])
    }

    @Test func pressWithoutSettlePausesOnlyBetweenDownAndUp() throws {
        try makePoster().press(0, flags: .maskShift, source: nil, hold: .milliseconds(2))

        #expect(posted.timeline.count == 3)
        #expect(posted.timeline[1] == .pause(.milliseconds(2)))
        #expect(posted.all.map(\.shift) == [true, true])
    }

    @Test func pressWithoutFlagsKeepsTheFlagsTheEventsWereBuiltWith() throws {
        let poster = makePoster { source, keyCode, isDown in
            let event = PostedKeyEvents.layoutFreeEvent(source: source, keyCode: keyCode, isDown: isDown)
            event?.flags = .maskShift
            return event
        }

        try poster.press(4, flags: nil, source: nil, hold: .milliseconds(2))

        #expect(posted.all.map(\.shift) == [true, true])
    }

    @Test func typePostsATaggedPairCarryingTheWholeCharacter() throws {
        try makePoster().type("👍🏽", source: nil, hold: .milliseconds(2), settle: .milliseconds(2))

        let tag = KeyEventPoster.syntheticEventTag
        #expect(posted.timeline == [
            .key(.init(keyCode: 0, isDown: true, shift: false, command: false, tag: tag, text: "👍🏽")),
            .pause(.milliseconds(2)),
            .key(.init(keyCode: 0, isDown: false, shift: false, command: false, tag: tag, text: "👍🏽")),
            .pause(.milliseconds(2)),
        ])
    }

    @Test(arguments: [(true, KeyEventPoster.ConstructionFailure.keyDown), (false, .keyUp)])
    func typePostsNothingWhenAnEventCannotBeBuilt(failingKeyDown: Bool, failure: KeyEventPoster.ConstructionFailure) {
        let poster = makePoster { source, keyCode, isDown in
            isDown == failingKeyDown ? nil : PostedKeyEvents.layoutFreeEvent(source: source, keyCode: keyCode, isDown: isDown)
        }

        #expect(throws: failure) {
            try poster.type("è", source: nil, hold: .milliseconds(2), settle: .milliseconds(2))
        }
        #expect(posted.timeline.isEmpty)
    }

    @Test(arguments: [(true, KeyEventPoster.ConstructionFailure.keyDown), (false, .keyUp)])
    func pressPostsNothingWhenAnEventCannotBeBuilt(failingKeyDown: Bool, failure: KeyEventPoster.ConstructionFailure) {
        let poster = makePoster { source, keyCode, isDown in
            isDown == failingKeyDown ? nil : PostedKeyEvents.layoutFreeEvent(source: source, keyCode: keyCode, isDown: isDown)
        }

        #expect(throws: failure) {
            try poster.press(4, flags: nil, source: nil, hold: .milliseconds(2), settle: .milliseconds(2))
        }
        #expect(posted.timeline.isEmpty)
    }

    @Test func pressReleasesTheKeyWhenItsTaskIsAlreadyCancelled() async throws {
        let poster = makePoster()
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            try poster.press(0, flags: nil, source: nil, hold: .milliseconds(2))
        }

        try await task.value
        #expect(posted.all.map(\.isDown) == [true, false])
    }
}
