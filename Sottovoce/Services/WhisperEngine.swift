import Foundation
@preconcurrency import WhisperKit

/// Transcribes with a Whisper model from `argmaxinc/whisperkit-coreml`, run on device by WhisperKit.
///
/// When a model fails to load, the engine tries its fallback model once.
actor WhisperEngine: TranscriptionEngine {
    private var model: (any LoadedWhisperModel)?
    private var isLoading = false
    private(set) var loadedModelID: String?
    
    nonisolated let loadProgress: AsyncStream<Double>
    private let progressContinuation: AsyncStream<Double>.Continuation
    private let fallbackModelID: String
    private let appendToLog: @Sendable (String) -> Void
    private let loadWhisperModel: @Sendable (String) async throws -> any LoadedWhisperModel
    
    var isModelLoaded: Bool {
        model != nil
    }
    
    /// `fallbackModelID` is loaded when another model fails to. `appendToLog` records load outcomes in the
    /// diagnostic log. `loadWhisperModel` loads the model with the given id, downloading it first when needed.
    init(
        fallbackModelID: String = WhisperModelOption.defaultID,
        appendToLog: @escaping @Sendable (String) -> Void = DiagnosticLog.app.append,
        loadWhisperModel: @escaping @Sendable (String) async throws -> any LoadedWhisperModel = WhisperEngine.downloadAndLoad
    ) {
        self.fallbackModelID = fallbackModelID
        self.appendToLog = appendToLog
        self.loadWhisperModel = loadWhisperModel
        (loadProgress, progressContinuation) = AsyncStream.makeStream()
    }
    
    func loadModel(id modelName: String) async {
        guard !isLoading && model == nil else {
            print("[TranscriptionService] Skipping load - isLoading: \(isLoading), whisperKit exists: \(model != nil)")
            return
        }
        
        isLoading = true
        progressContinuation.yield(0.0)
        
        let startTime = CFAbsoluteTimeGetCurrent()
        logProxySettings()
        
        do {
            progressContinuation.yield(0.1)
            print("[TranscriptionService] ⏳ Loading model: \(modelName)...")
            let loaded = try await loadWhisperModel(modelName)
            model = loaded
            
            let loadTime = CFAbsoluteTimeGetCurrent() - startTime
            loadedModelID = modelName
            
            let modelPath = loaded.folderPath ?? "unknown"
            print("[TranscriptionService] 📁 Model folder: \(modelPath)")
            appendToLog("[TranscriptionService] 📁 Model folder: \(modelPath)")
            
            progressContinuation.yield(1.0)
            print("[TranscriptionService] ✅ Model \(modelName) loaded successfully in \(String(format: "%.2f", loadTime))s")
            appendToLog("[TranscriptionService] ✅ Model \(modelName) loaded successfully in \(String(format: "%.2f", loadTime))s")
        } catch {
            let errorMessage = "[TranscriptionService] ❌ Failed to load model \(modelName): \(error)"
            print(errorMessage)
            appendToLog(errorMessage)
            
            if modelName != fallbackModelID {
                print("[TranscriptionService] 🔄 Retrying with default model...")
                appendToLog("[TranscriptionService] 🔄 Retrying with default model...")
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
        
        print("[TranscriptionService] 🎤 Transcribing \(String(format: "%.1f", audio.duration))s of audio with model: \(loadedModelID ?? "unknown")")
        
        let startTime = CFAbsoluteTimeGetCurrent()
        let options = Self.decodingOptions(
            language: request.language,
            promptTokens: promptTokens(for: request.vocabulary.prompt, in: model)
        )
        let segments = try await model.transcribe(audio.samples, options: options)
        
        let transcriptionTime = CFAbsoluteTimeGetCurrent() - startTime
        let speedFactor = audio.duration / transcriptionTime
        print("[TranscriptionService] ⚡ Transcription completed in \(String(format: "%.2f", transcriptionTime))s (speed factor: \(String(format: "%.1f", speedFactor))x)")
        
        return segments.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    /// The tokens of `prompt` that guide spelling and style, without the special tokens Whisper reserves
    /// for itself, or nil when there is no prompt or the model has no tokenizer.
    private func promptTokens(for prompt: String?, in model: any LoadedWhisperModel) -> [Int]? {
        guard let prompt, !prompt.isEmpty, let encoded = model.encode(" " + prompt) else { return nil }
        let tokens = encoded.tokens.filter { $0 < encoded.specialTokenBegin }
        print("[TranscriptionService] 📝 Custom vocabulary prompt: \"\(prompt)\" (\(tokens.count) tokens)")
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
            print("[TranscriptionService] 🗑️ Unloading model: \(loadedModelID)")
        }
        model = nil
        loadedModelID = nil
    }
    
    /// Loads `modelName` through WhisperKit on the foreground URL session, which honours the system proxy.
    private static func downloadAndLoad(_ modelName: String) async throws -> any LoadedWhisperModel {
        try await WhisperKit(
            model: modelName,
            verbose: true,
            logLevel: .debug,
            prewarm: true,
            load: true,
            download: true,
            useBackgroundDownloadSession: false
        )
    }
    
    /// Prints the proxy settings found in the environment and in the system configuration.
    private func logProxySettings() {
        let envVars = ["HTTP_PROXY", "HTTPS_PROXY", "http_proxy", "https_proxy", "ALL_PROXY", "NO_PROXY"]
        var foundProxy = false
        
        for envVar in envVars {
            if let value = ProcessInfo.processInfo.environment[envVar] {
                print("[TranscriptionService] 🌐 Environment \(envVar): \(value)")
                foundProxy = true
            }
        }
        
        if let proxySettings = CFNetworkCopySystemProxySettings()?.takeRetainedValue() as? [String: Any] {
            if let httpProxy = proxySettings["HTTPProxy"] as? String,
               let httpPort = proxySettings["HTTPPort"] as? Int,
               proxySettings["HTTPEnable"] as? Int == 1 {
                print("[TranscriptionService] 🌐 System HTTP Proxy: \(httpProxy):\(httpPort)")
                foundProxy = true
            }
            if let httpsProxy = proxySettings["HTTPSProxy"] as? String,
               let httpsPort = proxySettings["HTTPSPort"] as? Int,
               proxySettings["HTTPSEnable"] as? Int == 1 {
                print("[TranscriptionService] 🌐 System HTTPS Proxy: \(httpsProxy):\(httpsPort)")
                foundProxy = true
            }
            if let pacURL = proxySettings["ProxyAutoConfigURLString"] as? String,
               proxySettings["ProxyAutoConfigEnable"] as? Int == 1 {
                print("[TranscriptionService] 🌐 System PAC URL: \(pacURL)")
                foundProxy = true
            }
        }
        
        if !foundProxy {
            print("[TranscriptionService] 🌐 No proxy configured (direct connection)")
        }
    }
}
