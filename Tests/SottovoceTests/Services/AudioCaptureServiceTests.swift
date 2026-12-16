import Testing
@testable import Sottovoce

struct AudioCaptureServiceTests {
    @Test func stoppingPublishesZeroAndReturnsNoAudioWhenNothingWasCaptured() async {
        let service = AudioCaptureService()
        var levels = service.levelStream.makeAsyncIterator()

        let audio = await service.stopRecording()

        #expect(audio.samples.isEmpty)
        #expect(await levels.next() == 0)
    }
}
