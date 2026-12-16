import AVFoundation
import Testing
@testable import Sottovoce

struct AudioConverterTests {
    private func buffer(
        _ format: AVAudioFormat,
        frames: Int,
        fill: (Int, Int) -> Float = { frame, _ in Float(frame) / 10_000 }
    ) throws -> AVAudioPCMBuffer {
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(max(frames, 1))))
        buffer.frameLength = AVAudioFrameCount(frames)
        let channels = try #require(buffer.floatChannelData)
        for channel in 0..<Int(format.channelCount) {
            for frame in 0..<frames {
                channels[channel][frame] = fill(frame, channel)
            }
        }
        return buffer
    }

    private func floatFormat(sampleRate: Double, channels: AVAudioChannelCount) throws -> AVAudioFormat {
        try #require(AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: sampleRate, channels: channels, interleaved: false))
    }

    @Test func monoSixteenKilohertzIsCopiedAsItIs() throws {
        let format = try floatFormat(sampleRate: 16_000, channels: 1)
        let converter = try #require(AudioConverter(inputFormat: format))
        let input = try buffer(format, frames: 4_096)

        let samples = try #require(converter.samples(from: input))

        #expect(samples == (0..<4_096).map { Float($0) / 10_000 })
    }

    @Test func stereoFortyEightKilohertzBecomesAThirdAsManyMonoSamples() throws {
        let format = try floatFormat(sampleRate: 48_000, channels: 2)
        let converter = try #require(AudioConverter(inputFormat: format))
        let input = try buffer(format, frames: 4_800) { _, _ in 0.25 }

        let samples = try #require(converter.samples(from: input))

        #expect(abs(samples.count - 1_600) <= 32)
        #expect(abs(try #require(samples.last) - 0.25) < 0.001)
    }

    @Test func emptyMonoBufferGivesNoSamples() throws {
        let format = try floatFormat(sampleRate: 16_000, channels: 1)
        let converter = try #require(AudioConverter(inputFormat: format))

        #expect(converter.samples(from: try buffer(format, frames: 0)) == [])
    }

    @Test func emptyStereoBufferFailsToConvert() throws {
        let format = try floatFormat(sampleRate: 48_000, channels: 2)
        let converter = try #require(AudioConverter(inputFormat: format))

        #expect(converter.samples(from: try buffer(format, frames: 0)) == nil)
    }

    @Test func bufferTooShortForOneOutputFrameFailsToConvert() throws {
        let format = try floatFormat(sampleRate: 48_000, channels: 2)
        let converter = try #require(AudioConverter(inputFormat: format))

        #expect(converter.samples(from: try buffer(format, frames: 2)) == nil)
    }

    @Test func unreadableSamplesGiveNil() throws {
        let format = try #require(AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: 16_000, channels: 1, interleaved: false))
        let converter = try #require(AudioConverter(inputFormat: format))
        let input = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 1_024))
        input.frameLength = 1_024

        #expect(converter.samples(from: input) == nil)
    }
}
