import FluidAudio
import Foundation

/// Parakeet TDT Ultra loaded by FluidAudio.
struct FluidAudioParakeetModel: LoadedParakeetModel {
    private let manager: AsrManager

    /// Downloads the model named `id` into `directory`, or into FluidAudio's cache when it is nil, unless it is
    /// already there, then loads it. `progress` receives the download and load progress from 0 to 1, and whether
    /// files are arriving from the network.
    static func downloadAndLoad(
        id: String,
        into directory: URL?,
        progress: @escaping @Sendable (Double, Bool) -> Void
    ) async throws -> FluidAudioParakeetModel {
        guard id == ModelOption.parakeetUltraID else {
            throw TranscriptionError.unknownModel(id)
        }
        let models = try await AsrModels.downloadAndLoad(
            to: directory,
            version: .ultra,
            progressHandler: { progress($0.fractionCompleted, isFileDownload($0.phase)) }
        )
        let manager = AsrManager(config: .default)
        try await manager.loadModels(models)
        return FluidAudioParakeetModel(manager: manager)
    }

    /// FluidAudio reports a model already on disk as a download of no files.
    private static func isFileDownload(_ phase: DownloadPhase) -> Bool {
        if case .downloading(_, let totalFiles) = phase { return totalFiles > 0 }
        return false
    }

    func transcribe(_ samples: [Float], vocabulary: [String]) async throws -> String {
        await manager.setCustomVocabulary(vocabulary.map { CustomVocabularyTerm(text: $0) })
        var decoderState = TdtDecoderState.make(decoderLayers: await manager.decoderLayerCount)
        return try await manager.transcribe(samples, decoderState: &decoderState).text
    }
}
