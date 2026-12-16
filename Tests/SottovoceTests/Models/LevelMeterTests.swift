import Testing
@testable import Sottovoce

struct LevelMeterTests {
    private let start = ContinuousClock.now

    private func at(_ milliseconds: Int) -> ContinuousClock.Instant {
        start + .milliseconds(milliseconds)
    }

    @Test func floorIsZeroAndCeilingIsOne() throws {
        var floor = LevelMeter()
        var ceiling = LevelMeter()
        var silence = LevelMeter()
        var clipped = LevelMeter()

        let floorLevel = floor.level(of: Tone.samples(atDecibels: -55), at: at(0))
        let ceilingLevel = ceiling.level(of: Tone.samples(atDecibels: -15), at: at(0))

        #expect(try #require(floorLevel) < 0.001)
        #expect(try #require(ceilingLevel) > 0.999)
        #expect(silence.level(of: Tone.samples(atDecibels: -90), at: at(0)) == 0)
        #expect(clipped.level(of: Tone.samples(atDecibels: 0), at: at(0)) == 1)
    }

    @Test func midpointOfTheRangeIsHalf() throws {
        var meter = LevelMeter()

        let level = meter.level(of: Tone.samples(atDecibels: -35), at: at(0))

        #expect(abs(try #require(level) - 0.5) < 0.001)
    }

    @Test func risesAtOnceAndDecaysBySevenTenths() throws {
        var meter = LevelMeter()

        #expect(meter.level(of: Tone.samples(atDecibels: -90), at: at(0)) == 0)
        #expect(meter.level(of: Tone.samples(atDecibels: 0), at: at(40)) == 1)
        let afterSilence = meter.level(of: Tone.samples(atDecibels: -90), at: at(80))
        #expect(abs(try #require(afterSilence) - 0.7) < 0.0001)
        let afterHalf = meter.level(of: Tone.samples(atDecibels: -35), at: at(120))
        #expect(abs(try #require(afterHalf) - (0.7 * 0.7 + 0.5 * 0.3)) < 0.001)
    }

    @Test func emitsAtMostEveryFortyMillisecondsFromTheLastEmission() throws {
        var meter = LevelMeter()
        let loud = Tone.samples(atDecibels: 0)
        let quiet = Tone.samples(atDecibels: -90)

        #expect(meter.level(of: loud, at: at(0)) == 1)
        #expect(meter.level(of: quiet, at: at(39)) == nil)
        let smoothedThroughTheSkippedChunk = meter.level(of: quiet, at: at(40))
        #expect(abs(try #require(smoothedThroughTheSkippedChunk) - 0.49) < 0.0001)
        #expect(meter.level(of: loud, at: at(79)) == nil)
        #expect(meter.level(of: loud, at: at(80)) == 1)
    }

    @Test func emptyChunkEmitsNothingAndLeavesTheThrottleOpen() {
        var meter = LevelMeter()

        #expect(meter.level(of: [], at: at(0)) == nil)
        #expect(meter.level(of: Tone.samples(atDecibels: 0), at: at(0)) == 1)
    }

    @Test func resetReturnsToSilenceAndEmitsTheNextChunkAtOnce() {
        var meter = LevelMeter()
        #expect(meter.level(of: Tone.samples(atDecibels: 0), at: at(0)) == 1)

        meter.reset()

        #expect(meter.level(of: Tone.samples(atDecibels: -90), at: at(1)) == 0)
    }
}
