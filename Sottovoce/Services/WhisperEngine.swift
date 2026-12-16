import Foundation
import WhisperKit

/// Transcribes with a Whisper model from `argmaxinc/whisperkit-coreml`, run on device by WhisperKit.
///
/// When a model fails to load, the engine tries its fallback model once. Load progress gives the download the
/// bar up to `downloadShare` and reaches 1 when the downloaded model is loaded, since WhisperKit reports no
/// progress while it loads.
actor WhisperEngine: TranscriptionEngine {
    private var model: (any LoadedWhisperModel)?
    private var isLoading = false
    private(set) var loadedModelID: String?
    
    nonisolated let loadProgress: AsyncStream<Double>
    private let progressContinuation: AsyncStream<Double>.Continuation
    nonisolated let loadActivity: AsyncStream<ModelLoadActivity>
    private let activityContinuation: AsyncStream<ModelLoadActivity>.Continuation
    private let fallbackModelID: String
    private let console: @Sendable (String) -> Void
    private let appendToLog: @Sendable (String) -> Void
    private let loadWhisperModel: @Sendable (String, @escaping @Sendable (Double) -> Void) async throws -> any LoadedWhisperModel

    /// The part of the load progress the download fills.
    static let downloadShare = 0.8
    
    var isModelLoaded: Bool {
        model != nil
    }
    
    /// `fallbackModelID` is loaded when another model fails to. `console` receives progress lines and
    /// `appendToLog` records load outcomes in the diagnostic log. `loadWhisperModel` loads the model with
    /// the given id, downloading it first when needed, and reports the download progress from 0 to 1 to the
    /// closure it is given. A value below 1 means files are arriving; a model already on disk reports 1 at most.
    init(
        fallbackModelID: String = ModelOption.defaultID,
        console: @escaping @Sendable (String) -> Void,
        appendToLog: @escaping @Sendable (String) -> Void,
        loadWhisperModel: @escaping @Sendable (String, @escaping @Sendable (Double) -> Void) async throws -> any LoadedWhisperModel = WhisperEngine.downloadAndLoad
    ) {
        self.fallbackModelID = fallbackModelID
        self.console = console
        self.appendToLog = appendToLog
        self.loadWhisperModel = loadWhisperModel
        (loadProgress, progressContinuation) = AsyncStream.makeStream()
        (loadActivity, activityContinuation) = AsyncStream.makeStream()
    }
    
    func loadModel(id modelName: String) async {
        guard !isLoading && model == nil else {
            console("[WhisperEngine] Skipping load - isLoading: \(isLoading), whisperKit exists: \(model != nil)")
            return
        }
        
        isLoading = true
        progressContinuation.yield(0.0)
        activityContinuation.yield(ModelLoadActivity(modelID: modelName, isDownloading: false))
        
        let startTime = CFAbsoluteTimeGetCurrent()
        ProxyDiagnostics.lines(
            environment: ProcessInfo.processInfo.environment,
            system: CFNetworkCopySystemProxySettings()?.takeRetainedValue() as? [String: Any] ?? [:]
        ).forEach(console)
        
        let progress = RisingProgress(step: 0.01, ceiling: Self.downloadShare)
        do {
            console("[WhisperEngine] ⏳ Loading model: \(modelName)...")
            let loaded = try await loadWhisperModel(modelName) { [progressContinuation, activityContinuation] downloaded in
                activityContinuation.yield(ModelLoadActivity(modelID: modelName, isDownloading: downloaded < 1))
                progress.report(downloaded * Self.downloadShare) { progressContinuation.yield($0) }
            }
            activityContinuation.yield(ModelLoadActivity(modelID: modelName, isDownloading: false))
            model = loaded
            
            let loadTime = CFAbsoluteTimeGetCurrent() - startTime
            loadedModelID = modelName
            
            let modelPath = loaded.folderPath ?? "unknown"
            report("[WhisperEngine] 📁 Model folder: \(modelPath)")
            
            progressContinuation.yield(1.0)
            report("[WhisperEngine] ✅ Model \(modelName) loaded successfully in \(String(format: "%.2f", loadTime))s")
        } catch {
            activityContinuation.yield(ModelLoadActivity(modelID: modelName, isDownloading: false))
            report("[WhisperEngine] ❌ Failed to load model \(modelName): \(ErrorCode(error))")
            
            if modelName != fallbackModelID {
                report("[WhisperEngine] 🔄 Retrying with default model...")
                isLoading = false
                await loadModel(id: fallbackModelID)
                return
            }
            progressContinuation.yield(0.0)
        }
        
        isLoading = false
    }
    
    func transcribe(_ request: TranscriptionRequest) async throws -> String {
        guard let model else {
            throw TranscriptionError.modelNotLoaded
        }
        
        let audio = request.audio
        guard !audio.isTooShort else {
            throw TranscriptionError.audioTooShort
        }
        
        console("[WhisperEngine] 🎤 Transcribing \(String(format: "%.1f", audio.duration))s of audio with model: \(loadedModelID ?? "unknown")")
        
        let startTime = CFAbsoluteTimeGetCurrent()
        let options = Self.decodingOptions(
            language: request.language,
            promptTokens: promptTokens(for: request.vocabulary.prompt, in: model)
        )
        let segments = try await model.transcribe(audio.samples, options: options)
        
        let transcriptionTime = CFAbsoluteTimeGetCurrent() - startTime
        let speedFactor = audio.duration / transcriptionTime
        console("[WhisperEngine] ⚡ Transcription completed in \(String(format: "%.2f", transcriptionTime))s (speed factor: \(String(format: "%.1f", speedFactor))x)")
        
        return segments.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    /// The tokens of `prompt` that guide spelling and style, without the special tokens Whisper reserves
    /// for itself, or nil when there is no prompt or the model has no tokenizer.
    private func promptTokens(for prompt: String?, in model: any LoadedWhisperModel) -> [Int]? {
        guard let prompt, !prompt.isEmpty, let encoded = model.encode(" " + prompt) else { return nil }
        let tokens = encoded.tokens.filter { $0 < encoded.specialTokenBegin }
        console("[WhisperEngine] 📝 Custom vocabulary prompt: \(tokens.count) tokens")
        return tokens
    }
    
    /// Decoding options for `language`, where an empty code asks the model to detect the language,
    /// with `promptTokens` from the custom vocabulary.
    static func decodingOptions(language: String, promptTokens: [Int]?) -> DecodingOptions {
        DecodingOptions(
            task: .transcribe,
            language: language.isEmpty ? nil : language,
            detectLanguage: language.isEmpty,
            skipSpecialTokens: true,
            withoutTimestamps: true,
            promptTokens: promptTokens
        )
    }
    
    func unloadModel() {
        if let loadedModelID {
            console("[WhisperEngine] 🗑️ Unloading model: \(loadedModelID)")
        }
        model = nil
        loadedModelID = nil
    }
    
    /// Downloads `modelName` through WhisperKit on the foreground URL session, which honours the system proxy,
    /// reporting the download to `progress`, then loads it.
    private static func downloadAndLoad(
        _ modelName: String,
        progress: @escaping @Sendable (Double) -> Void
    ) async throws -> any LoadedWhisperModel {
        let folder = try await WhisperKit.download(
            variant: modelName,
            useBackgroundSession: false,
            progressCallback: { progress($0.fractionCompleted) }
        )
        return try await WhisperKit(sdkConfiguration(modelFolder: folder.path))
    }

    /// The WhisperKit configuration that loads the downloaded model in `modelFolder`. WhisperKit applies its
    /// log level to the whole process and its logs carry prompts and decoded text, so the SDK logs nothing.
    static func sdkConfiguration(modelFolder: String) -> WhisperKitConfig {
        WhisperKitConfig(
            modelFolder: modelFolder,
            verbose: false,
            logLevel: .none,
            prewarm: true,
            load: true,
            download: false
        )
    }

    private func report(_ message: String) {
        console(message)
        appendToLog(message)
    }
}
