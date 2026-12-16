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
}
