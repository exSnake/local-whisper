import Foundation

/// What the menu bar popover and the status item show, derived from the dictation, model and
/// permission state. The views bind to it and decide nothing themselves.
struct MenuBarStatus: Equatable {
    /// Colour role of the header dot and the menu bar glyph.
    enum Tone: Equatable {
        case ready
        case busy
        case recording
        case transcribing
        case attention
    }

    /// The block under the header, which changes with the dictation state.
    enum Block: Equatable {
        case hint(String)
        case recording
        case transcribing
        case error(String)
        case none
    }

    /// The model row: the model in memory, or the selected one while none is.
    struct ModelRow: Equatable {
        enum Mark: Equatable {
            case loaded
            case progress(Double)
            case none
        }

        let title: String
        let detail: String?
        let mark: Mark
        /// Short message from the model controller, shown under the row.
        let notice: ModelNotice?
    }

    let statusLine: String
    let tone: Tone
    let block: Block
    /// Short message from the dictation session, shown under the block in the attention colour.
    let sessionNotice: String?
    let model: ModelRow
    let microphoneGranted: Bool
    let accessibilityGranted: Bool
    /// The name System Settings shows for the Accessibility permission.
    let accessibilityName: AccessibilityPermissionName
    /// Whether Accessibility is granted while the shortcut could not start until Sottovoce is reopened.
    let needsRelaunch: Bool
    /// Text of the last transcription, nil when there is none.
    let lastTranscription: String?

    /// `model` is the catalog entry of the model in memory when one is loaded, of the selected model
    /// otherwise. `loadPhase` is the load in flight. `accessibilityName` names the Accessibility permission as System Settings does. `language` is a language code, empty when the model detects it. `deliveryFailure` keeps
    /// the status on the kept-back text until the next recording starts.
    init(
        state: TranscriptionState,
        model: ModelOption?,
        isModelLoaded: Bool,
        loadPhase: ModelLoadPhase = .idle,
        language: String,
        microphoneGranted: Bool,
        accessibilityGranted: Bool,
        accessibilityName: AccessibilityPermissionName,
        needsRelaunch: Bool = false,
        lastTranscription: String,
        deliveryFailure: DeliveryFailure? = nil,
        modelNotice: ModelNotice? = nil
    ) {
        let loaded = isModelLoaded && model != nil
        let downloading = if case .downloading = loadPhase { true } else { false }
        let failed = !loaded && loadPhase == .idle && modelNotice?.needsAttention == true
        let failureShowing = deliveryFailure.map { state == .error($0.localizedDescription) } ?? false
        let keptBack = deliveryFailure != nil && (state == .idle || failureShowing)

        switch state {
        case .recording:
            (statusLine, tone) = ("Recording", .recording)
        case .transcribing:
            (statusLine, tone) = ("Transcribing", .transcribing)
        case .error where keptBack:
            (statusLine, tone) = ("Text kept back", .attention)
        case .error:
            (statusLine, tone) = ("Last dictation failed", .attention)
        case .idle where !microphoneGranted:
            (statusLine, tone) = ("Needs Microphone access", .attention)
        case .idle where !accessibilityGranted:
            (statusLine, tone) = (accessibilityName.missingStatus, .attention)
        case .idle where needsRelaunch:
            (statusLine, tone) = ("Needs a restart", .attention)
        case .idle where failed:
            (statusLine, tone) = ("No model loaded", .attention)
        case .idle where keptBack:
            (statusLine, tone) = ("Text kept back", .attention)
        case .idle where downloading:
            (statusLine, tone) = ("Downloading model", .busy)
        case .idle where !loaded:
            (statusLine, tone) = ("Loading model", .busy)
        case .idle:
            (statusLine, tone) = ("Ready", .ready)
        }

        switch state {
        case .recording: block = .recording
        case .transcribing: block = .transcribing
        case .error(let message): block = .error(message)
        case .idle: block = tone == .ready ? .hint("Hold to talk. Double-tap for hands-free.") : .none
        }

        self.model = Self.modelRow(
            model: model,
            loaded: loaded,
            loadPhase: loadPhase,
            language: language,
            microphoneGranted: microphoneGranted,
            notice: modelNotice
        )
        self.sessionNotice = Self.sessionNotice(deliveryFailure: keptBack ? deliveryFailure : nil, isShowing: failureShowing)
        self.microphoneGranted = microphoneGranted
        self.accessibilityGranted = accessibilityGranted
        self.accessibilityName = accessibilityName
        self.needsRelaunch = needsRelaunch
        self.lastTranscription = lastTranscription.isEmpty ? nil : lastTranscription
    }

    /// Title of the Accessibility row in the permissions block.
    var accessibilityTitle: String {
        accessibilityName.title
    }

    /// Whether the permissions block is shown.
    var showsPermissions: Bool {
        !microphoneGranted || !accessibilityGranted || needsRelaunch
    }

    /// Accessibility label of the status item button.
    var accessibilityLabel: String {
        "Sottovoce, \(statusLine)"
    }

    private static func modelRow(
        model: ModelOption?,
        loaded: Bool,
        loadPhase: ModelLoadPhase,
        language: String,
        microphoneGranted: Bool,
        notice: ModelNotice?
    ) -> ModelRow {
        if loaded, let model {
            return ModelRow(title: model.name, detail: languageLabel(language, model: model), mark: .loaded, notice: notice)
        }
        switch loadPhase {
        case .downloading(let loading, let progress):
            let percent = "\(Int((progress * 100).rounded(.down)))%"
            return ModelRow(title: loading.name, detail: percent, mark: .progress(progress), notice: notice)
        case .loading(let loading):
            return ModelRow(title: "Loading \(loading.name)", detail: nil, mark: .none, notice: notice)
        case .idle:
            break
        }
        guard let model else {
            return ModelRow(title: "No model loaded", detail: nil, mark: .none, notice: notice)
        }
        if !microphoneGranted {
            return ModelRow(title: "No model loaded", detail: "Loads after Microphone access is allowed.", mark: .none, notice: notice)
        }
        if notice?.needsAttention == true {
            return ModelRow(title: "No model loaded", detail: nil, mark: .none, notice: notice)
        }
        return ModelRow(title: "Loading \(model.name)", detail: nil, mark: .none, notice: notice)
    }

    /// Where to find the kept-back text, after what happened unless the error block already says it.
    private static func sessionNotice(deliveryFailure: DeliveryFailure?, isShowing: Bool) -> String? {
        guard let deliveryFailure else { return nil }
        let place = "Copy it from Last transcription."
        return isShowing ? place : "\(deliveryFailure.localizedDescription). \(place)"
    }

    private static func languageLabel(_ code: String, model: ModelOption) -> String {
        guard model.acceptsLanguageChoice, !code.isEmpty else { return "Detects the language" }
        return Locale(identifier: "en").localizedString(forLanguageCode: code) ?? code
    }
}
