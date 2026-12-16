import Testing
@testable import Sottovoce

@MainActor
struct QuitGateTests {
    private let sleeper = ManualSleeper()
    private let gate = Gate()
    private let events = EventRecorder()
    private let limit = Duration.seconds(2)

    private func start() {
        let quit = QuitGate(limit: limit, sleep: { [sleeper] in try await sleeper.sleep(for: $0) })
        quit.run({ [gate, events] in
            await gate.pass()
            await events.record("restored")
        }, then: { [events] in
            events.record("replied")
        })
    }

    @Test func aRestoreThatNeverReturnsIsAnsweredOnceAtTheLimit() async {
        start()
        #expect(await gate.waitForArrival())
        #expect(await eventually { sleeper.deadlines == [limit] })

        sleeper.advance(by: limit - .milliseconds(1))
        #expect(events.events.isEmpty)

        sleeper.advance(by: .milliseconds(1))
        #expect(await eventually { events.events == ["replied"] })

        await gate.open()
        #expect(await eventually { events.events == ["replied", "restored"] })
    }

    @Test func aRestoreThatReturnsInTimeIsAnsweredOnceAndEndsTheDeadline() async {
        start()
        #expect(await gate.waitForArrival())
        await gate.open()

        #expect(await eventually { events.events == ["restored", "replied"] })
        #expect(await eventually { sleeper.deadlines.isEmpty })
        sleeper.advance(by: limit)
        #expect(events.events == ["restored", "replied"])
    }
}
