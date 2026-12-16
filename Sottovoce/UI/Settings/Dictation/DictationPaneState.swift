/// What the Dictation pane shows for the shortcut in use and the recorder.
struct DictationPaneState: Equatable {
    /// What the Shortcut section says under its rows.
    enum Footer: Equatable {
        case none
        /// How to record a shortcut, while the recorder listens.
        case captureHint
        /// How to free the Globe key for dictation, while the shortcut uses it.
        case globeNote
    }

    let keycaps: [Keycap]
    let isCapturing: Bool
    /// The preset matching the shortcut in use, if any.
    let currentPreset: ShortcutPreset?
    let footer: Footer

    /// `keycaps` draw `shortcut`, the shortcut in use.
    init(shortcut: Shortcut, keycaps: [Keycap], isCapturing: Bool) {
        self.keycaps = keycaps
        self.isCapturing = isCapturing
        currentPreset = ShortcutPreset.all.first { $0.shortcut == shortcut }
        if isCapturing {
            footer = .captureHint
        } else if keycaps.contains(.globe) {
            footer = .globeNote
        } else {
            footer = .none
        }
    }
}
