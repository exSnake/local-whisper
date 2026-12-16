import Testing
@testable import Sottovoce

struct AudioCaptureServiceTests {
    private let input = FakeAudioInput()
    private let clock = SteppingClock()
    private let service: AudioCaptureService

    init() {
        service = AudioCaptureService(input: input, now: clock.now)
    }

    /// Sends a chunk and returns once the service has finished handling it.
    private func deliver(_ samples: [Float], readings: inout AsyncStream<Void>.Iterator) async {
        input.send(samples)
        await readings.next()
        await #expect(throws: AudioCaptureError.self) { try await service.startRecording() }
    }

    @Test func stoppingPublishesZeroAndReturnsNoAudioWhenNothingWasCaptured() async {
        var levels = service.levelStream.makeAsyncIterator()

        let audio = await service.stopRecording()

        #expect(audio.samples.isEmpty)
        #expect(await levels.next() == 0)
    }

    @Test func stoppingReturnsTheDeliveredChunksAndReplacesTheUnreadLevelWithZero() async throws {
        var readings = clock.readings.makeAsyncIterator()
        var levels = service.levelStream.makeAsyncIterator()
        let first = Tone.samples(atDecibels: 0, count: 4)
        let second = Tone.samples(atDecibels: -90, count: 3)
        try await service.startRecording()

        await deliver(first, readings: &readings)
        await deliver(second, readings: &readings)
        let audio = await service.stopRecording()

        #expect(audio.samples == first + second)
        #expect(await levels.next() == 0)
    }

    @Test func levelStreamKeepsOnlyTheNewestUnreadLevel() async throws {
        var readings = clock.readings.makeAsyncIterator()
        var levels = service.levelStream.makeAsyncIterator()
        try await service.startRecording()

        await deliver(Tone.samples(atDecibels: 0), readings: &readings)
        clock.advance(by: .milliseconds(40))
        await deliver(Tone.samples(atDecibels: -90), readings: &readings)

        let level = await levels.next()
        #expect(abs(try #require(level) - 0.7) < 0.0001)
    }

    @Test func chunkWithinFortyMillisecondsOnlyFeedsTheNextLevel() async throws {
        var readings = clock.readings.makeAsyncIterator()
        var levels = service.levelStream.makeAsyncIterator()
        try await service.startRecording()

        await deliver(Tone.samples(atDecibels: 0), readings: &readings)
        #expect(await levels.next() == 1)
        clock.advance(by: .milliseconds(39))
        await deliver(Tone.samples(atDecibels: -90), readings: &readings)
        clock.advance(by: .milliseconds(1))
        await deliver(Tone.samples(atDecibels: -90), readings: &readings)

        let level = await levels.next()
        #expect(abs(try #require(level) - 0.49) < 0.0001)
    }

    @Test func aNewRecordingStartsFromSilenceAndEmptyAudio() async throws {
        var readings = clock.readings.makeAsyncIterator()
        var levels = service.levelStream.makeAsyncIterator()
        try await service.startRecording()
        await deliver(Tone.samples(atDecibels: 0, count: 4), readings: &readings)
        _ = await service.stopRecording()
        #expect(await levels.next() == 0)

        try await service.startRecording()
        await deliver(Tone.samples(atDecibels: -90, count: 2), readings: &readings)
        let level = await levels.next()
        let audio = await service.stopRecording()

        #expect(level == 0)
        #expect(audio.samples.count == 2)
    }

    @Test func aChunkDeliveredJustBeforeStoppingIsPartOfTheRecording() async throws {
        let chunk = Tone.samples(atDecibels: 0, count: 4)
        try await service.startRecording()

        input.send(chunk)
        let audio = await service.stopRecording()

        #expect(audio.samples == chunk)
    }

    @Test func aChunkOfTheStoppedRecordingNeverReachesTheNextOne() async throws {
        var readings = clock.readings.makeAsyncIterator()
        try await service.startRecording()
        _ = await service.stopRecording()
        let next = Tone.samples(atDecibels: 0, count: 2)

        try await service.startRecording()
        input.sendAfterStop(Tone.samples(atDecibels: 0, count: 5))
        await deliver(next, readings: &readings)
        let audio = await service.stopRecording()

        #expect(audio.samples == next)
    }
}
