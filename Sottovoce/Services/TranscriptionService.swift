import Foundation
@preconcurrency import WhisperKit

/// Handles local transcription using WhisperKit
actor TranscriptionService: Transcribing {
    private var whisperKit: (any LoadedWhisperModel)?
    private var isLoading = false
    private var currentModelName: String?
    
    private let progressContinuation: AsyncStream<Double>.Continuation
    private let appendToLog: @Sendable (String) -> Void
    private let loadWhisperModel: @Sendable (String) async throws -> any LoadedWhisperModel
    let loadProgressStream: AsyncStream<Double>
    
    var isModelLoaded: Bool {
        whisperKit != nil
    }
    
    var loadedModelName: String? {
        currentModelName
    }
    
    /// `appendToLog` records load outcomes in the diagnostic log. `loadWhisperModel` loads the model with
    /// the given id, downloading it first when needed.
    init(
        appendToLog: @escaping @Sendable (String) -> Void = DiagnosticLog.app.append,
        loadWhisperModel: @escaping @Sendable (String) async throws -> any LoadedWhisperModel = TranscriptionService.downloadAndLoad
    ) {
        self.appendToLog = appendToLog
        self.loadWhisperModel = loadWhisperModel
        var continuation: AsyncStream<Double>.Continuation!
        self.loadProgressStream = AsyncStream { continuation = $0 }
        self.progressContinuation = continuation
    }
    
    /// The model loaded when none is saved, and the one tried when another fails to load.
    static let defaultModel = "openai_whisper-large-v3-v20240930_turbo_632MB"
    
    /// Load a Whisper model from `argmaxinc/whisperkit-coreml`, downloading it on first use.
    /// If `modelName` fails to load, `defaultModel` is tried instead.
    /// The models offered in Settings are listed in `docs/models.md`.
    func loadModel(modelName: String = TranscriptionService.defaultModel) async {
        guard !isLoading && whisperKit == nil else { 
            print("[TranscriptionService] Skipping load - isLoading: \(isLoading), whisperKit exists: \(whisperKit != nil)")
            return 
        }
        
        isLoading = true
        progressContinuation.yield(0.0)
        
        let startTime = CFAbsoluteTimeGetCurrent()
        
        // Log proxy settings for debugging
        logProxySettings()
        
        do {
            progressContinuation.yield(0.1)
            print("[TranscriptionService] ⏳ Loading model: \(modelName)...")
            
            // Initialize WhisperKit with model variant
            // WhisperKit will download from HuggingFace if not cached
            // Use verbose mode to see download progress
            // Note: useBackgroundDownloadSession=false ensures we use the default URLSession
            // which respects system proxy settings
            whisperKit = try await loadWhisperModel(modelName)
            
            let loadTime = CFAbsoluteTimeGetCurrent() - startTime
            currentModelName = modelName
            
            // Log actual model info from WhisperKit
            if let wk = whisperKit {
                let modelPath = wk.folderPath ?? "unknown"
                print("[TranscriptionService] 📁 Model folder: \(modelPath)")
                appendToLog("[TranscriptionService] 📁 Model folder: \(modelPath)")
            }
            
            progressContinuation.yield(1.0)
            print("[TranscriptionService] ✅ Model \(modelName) loaded successfully in \(String(format: "%.2f", loadTime))s")
            appendToLog("[TranscriptionService] ✅ Model \(modelName) loaded successfully in \(String(format: "%.2f", loadTime))s")
        } catch {
            let errorMessage = "[TranscriptionService] ❌ Failed to load model \(modelName): \(error)"
            print(errorMessage)
            appendToLog(errorMessage)
            
            // Try with a smaller model as fallback
            if modelName != Self.defaultModel {
                print("[TranscriptionService] 🔄 Retrying with default model...")
                appendToLog("[TranscriptionService] 🔄 Retrying with default model...")
                isLoading = false
                await loadModel(modelName: Self.defaultModel)
                return
            }
            progressContinuation.yield(0.0)
        }
        
        isLoading = false
    }
    
    /// Transcribe audio data to text
    /// - Parameters:
    ///   - audio: The audio data to transcribe
    ///   - language: Language code (e.g., "en", "zh") or empty for auto-detect
    ///   - prompt: Optional initial prompt with custom vocabulary to improve accuracy.
    ///             This is not an LLM-style prompt - it provides examples of spelling and style
    ///             that the model should follow. Works best with larger models.
    func transcribe(_ audio: AudioData, language: String = "en", prompt: String? = nil) async throws -> String {
        guard let whisper = whisperKit else {
            throw TranscriptionError.modelNotLoaded
        }
        
        guard !audio.isTooShort else {
            throw TranscriptionError.audioTooShort
        }
        
        let audioDuration = Double(audio.samples.count) / 16000.0  // 16kHz sample rate
        print("[TranscriptionService] 🎤 Transcribing \(String(format: "%.1f", audioDuration))s of audio with model: \(currentModelName ?? "unknown")")
        
        let startTime = CFAbsoluteTimeGetCurrent()
        
        // Build prompt tokens from custom vocabulary if provided
        // The prompt tokens guide the model's spelling and style without being an instruction
        var promptTokens: [Int]? = nil
        if let prompt = prompt, !prompt.isEmpty, let encoded = whisper.encode(" " + prompt) {
            // Encode the prompt text and filter out special tokens
            // Special tokens (>= specialTokenBegin) should not be included in the prompt
            promptTokens = encoded.tokens.filter { $0 < encoded.specialTokenBegin }
            print("[TranscriptionService] 📝 Custom vocabulary prompt: \"\(prompt)\" (\(promptTokens?.count ?? 0) tokens)")
        }
        
        let options = Self.decodingOptions(language: language, promptTokens: promptTokens)

        let results = try await whisper.transcribe(audio.samples, options: options)
        
        let transcriptionTime = CFAbsoluteTimeGetCurrent() - startTime
        let speedFactor = audioDuration / transcriptionTime
        
        print("[TranscriptionService] ⚡ Transcription completed in \(String(format: "%.2f", transcriptionTime))s (speed factor: \(String(format: "%.1f", speedFactor))x)")
        
        // Combine all segments into final text
        let text = results.joined(separator: " ")
        
        // Clean up the text
        return text.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)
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

    private static func downloadAndLoad(_ modelName: String) async throws -> any LoadedWhisperModel {
        // Use verbose mode to see download progress
        // Note: useBackgroundDownloadSession=false ensures we use the default URLSession
        // which respects system proxy settings
        try await WhisperKit(
            model: modelName,
            verbose: true,
            logLevel: .debug,
            prewarm: true,
            load: true,
            download: true,
            useBackgroundDownloadSession: false  // Use foreground session for proxy compatibility
        )
    }
    
    /// Unload the model to free memory
    func unloadModel() {
        if let modelName = currentModelName {
            print("[TranscriptionService] 🗑️ Unloading model: \(modelName)")
        }
        whisperKit = nil
        currentModelName = nil
    }
    
    /// Log system proxy settings for debugging network issues
    private func logProxySettings() {
        // Check environment variables that some tools use
        let envVars = ["HTTP_PROXY", "HTTPS_PROXY", "http_proxy", "https_proxy", "ALL_PROXY", "NO_PROXY"]
        var foundProxy = false
        
        for envVar in envVars {
            if let value = ProcessInfo.processInfo.environment[envVar] {
                print("[TranscriptionService] 🌐 Environment \(envVar): \(value)")
                foundProxy = true
            }
        }
        
        // Check system proxy settings via CFNetwork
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
