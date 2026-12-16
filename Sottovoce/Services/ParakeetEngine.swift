import Foundation

/// Transcribes with NVIDIA Parakeet TDT Ultra, run on device by FluidAudio.
///
/// The model detects the language of each recording and ignores the language of the request: FluidAudio's
/// language option only filters the script of the output, and filtering can rewrite words spelled in another
/// script. The vocabulary of the request biases decoding towards its terms; FluidAudio skips terms shorter
/// than three letters. A failed load leaves no model loaded.
actor ParakeetEngine: TranscriptionEngine {
    private var model: (any LoadedParakeetModel)?
    private var isLoading = false
    private(set) var loadedModelID: String?

    nonisolated let loadProgress: AsyncStream<Double>
    private let progressContinuation: AsyncStream<Double>.Continuation
    nonisolated let loadActivity: AsyncStream<ModelLoadActivity>
    private let activityContinuation: AsyncStream<ModelLoadActivity>.Continuation
    private let appendToLog: @Sendable (String) -> Void
    private let loadParakeetModel: @Sendable (String, @escaping @Sendable (Double, Bool) -> Void) async throws -> any LoadedParakeetModel

    var isModelLoaded: Bool {
        model != nil
    }

    /// `appendToLog` records load outcomes in the diagnostic log. `loadParakeetModel` loads the model with the
    /// given id, downloading it first when needed, and reports its progress from 0 to 1 to the closure it is given,
    /// once per component of the load, with whether files are arriving from the network. The engine forwards the
    /// progress as one rising series that reaches 1 when the load succeeds.
    init(
        appendToLog: @escaping @Sendable (String) -> Void,
        loadParakeetModel: @escaping @Sendable (String, @escaping @Sendable (Double, Bool) -> Void) async throws -> any LoadedParakeetModel = {
            try await FluidAudioParakeetModel.downloadAndLoad(id: $0, into: nil, progress: $1)
        }
    ) {
        self.appendToLog = appendToLog
        self.loadParakeetModel = loadParakeetModel
        (loadProgress, progressContinuation) = AsyncStream.makeStream()
        (loadActivity, activityContinuation) = AsyncStream.makeStream()
    }

    func loadModel(id: String) async {
        guard !isLoading, model == nil else { return }
        isLoading = true
        defer {
            isLoading = false
            activityContinuation.yield(ModelLoadActivity(modelID: id, isDownloading: false))
        }
        progressContinuation.yield(0)
        activityContinuation.yield(ModelLoadActivity(modelID: id, isDownloading: false))
        let start = ContinuousClock.now
        let progress = RisingProgress(step: 0.01, ceiling: 0.99)
        do {
            model = try await loadParakeetModel(id) { [progressContinuation, activityContinuation] value, isDownloading in
                activityContinuation.yield(ModelLoadActivity(modelID: id, isDownloading: isDownloading))
                progress.report(value) { progressContinuation.yield($0) }
            }
            loadedModelID = id
            progressContinuation.yield(1)
            appendToLog("[ParakeetEngine] Model \(id) loaded in \(start.duration(to: .now))")
        } catch {
            appendToLog("[ParakeetEngine] Failed to load model \(id): \(ErrorCode(error))")
            progressContinuation.yield(0)
        }
    }

    func unloadModel() {
        model = nil
        loadedModelID = nil
    }

    func transcribe(_ request: TranscriptionRequest) async throws -> String {
        guard let model else {
            throw TranscriptionError.modelNotLoaded
        }
        guard !request.audio.isTooShort else {
            throw TranscriptionError.audioTooShort
        }
        let text = try await model.transcribe(request.audio.samples, vocabulary: request.vocabulary.terms)
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
