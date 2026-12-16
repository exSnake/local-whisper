import Testing
@testable import Sottovoce

struct AudioDataTests {
    @Test func durationAssumesSixteenKilohertz() {
        let audio = AudioData(samples: Array(repeating: 0, count: 24_000))
        #expect(audio.sampleRate == 16_000)
        #expect(audio.duration == 1.5)
    }

    @Test func shorterThanHalfASecondIsTooShort() {
        #expect(AudioData(samples: Array(repeating: 0, count: 7_999)).isTooShort)
        #expect(!AudioData(samples: Array(repeating: 0, count: 8_000)).isTooShort)
        #expect(AudioData(samples: []).isTooShort)
    }

    @Test func longerThanThirtyMinutesIsTooLong() {
        #expect(!AudioData(samples: Array(repeating: 0, count: 16_000 * 1_800)).isTooLong)
        #expect(AudioData(samples: Array(repeating: 0, count: 16_000 * 1_800 + 1)).isTooLong)
    }
}
