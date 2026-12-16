import AVFoundation
import Foundation
import Testing
@testable import Sottovoce

/// Downloads Parakeet Ultra into a temporary directory through the real loader and transcribes speech made by the
/// system voices. Runs only with `SOTTOVOCE_E2E=1`.
@Suite(.enabled(if: ProcessInfo.processInfo.environment["SOTTOVOCE_E2E"] == "1"), .serialized)
struct ParakeetEndToEndTests {
    private let directory = TemporaryDirectory()

    @Test func transcribesItalianAndEnglish() async throws {
        let modelFolder = directory.url.appendingPathComponent("parakeet-ultra")
        let engine = ParakeetEngine(
            appendToLog: { print($0) },
            loadParakeetModel: { try await FluidAudioParakeetModel.downloadAndLoad(id: $0, into: modelFolder, progress: $1) }
        )
        let clock = ContinuousClock()
        let progress = Task {
            var values: [Double] = []
            for await value in engine.loadProgress {
                values.append(value)
                if value == 1 { break }
            }
            return values
        }

        let loadTime = await clock.measure { await engine.loadModel(id: ModelOption.parakeetUltraID) }
        try #require(await engine.isModelLoaded)
        print("[E2E] Parakeet Ultra downloaded and loaded in \(loadTime)")
        let reported = await progress.value
        print("[E2E] Model folder on disk: \(megabytes(in: modelFolder)) MB")
        await engine.unloadModel()
        let cachedLoadTime = await clock.measure { await engine.loadModel(id: ModelOption.parakeetUltraID) }
        try #require(await engine.isModelLoaded)
        print("[E2E] Loaded again from the folder in \(cachedLoadTime)")
        print("[E2E] \(reported.count) progress values: \(reported.map { String(format: "%.2f", $0) }.joined(separator: " "))")
        #expect(reported == reported.sorted())
        #expect(reported.last == 1)
        #expect(reported.dropLast().allSatisfy { $0 < 1 })

        let italian = try await transcribe(
            "Oggi a Milano piove, domani andiamo al mare con gli amici.",
            voice: "Alice", language: "it", with: engine, clock: clock
        )
        #expect(italian.lowercased().contains("milano"))
        #expect(italian.lowercased().contains("mare"))
        #expect(italian.lowercased().contains("amici"))

        let english = try await transcribe(
            "The quick brown fox jumps over the lazy dog near the river.",
            voice: "Samantha", language: "", with: engine, clock: clock
        )
        #expect(english.lowercased().contains("fox"))
        #expect(english.lowercased().contains("dog"))
        #expect(english.lowercased().contains("river"))
    }

    private func transcribe(
        _ sentence: String,
        voice: String,
        language: String,
        with engine: ParakeetEngine,
        clock: ContinuousClock
    ) async throws -> String {
        let audio = try speak(sentence, voice: voice)
        var text = ""
        let elapsed = try await clock.measure {
            text = try await engine.transcribe(TranscriptionRequest(audio: audio, language: language, vocabulary: Vocabulary()))
        }
        print("[E2E] \(voice), \(String(format: "%.1f", audio.duration)) s of audio in \(elapsed): \(text)")
        return text
    }

    /// `sentence` read by the system voice `voice`, as 16 kHz mono samples.
    private func speak(_ sentence: String, voice: String) throws -> AudioData {
        let file = directory.url.appendingPathComponent("\(voice).wav")
        let say = Process()
        say.executableURL = URL(fileURLWithPath: "/usr/bin/say")
        say.arguments = ["-v", voice, "-o", file.path, "--data-format=LEF32@16000", sentence]
        try say.run()
        say.waitUntilExit()
        try #require(say.terminationStatus == 0)

        let audioFile = try AVAudioFile(forReading: file, commonFormat: .pcmFormatFloat32, interleaved: false)
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: audioFile.processingFormat, frameCapacity: AVAudioFrameCount(audioFile.length)))
        try audioFile.read(into: buffer)
        let channel = try #require(buffer.floatChannelData?[0])
        return AudioData(samples: Array(UnsafeBufferPointer(start: channel, count: Int(buffer.frameLength))))
    }

    /// The size of the files under `folder`, in decimal megabytes.
    private func megabytes(in folder: URL) -> Int {
        let files = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: [.fileSizeKey])
        let bytes = (files?.allObjects as? [URL] ?? []).reduce(0) { total, file in
            total + ((try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
        }
        return bytes / 1_000_000
    }
}
