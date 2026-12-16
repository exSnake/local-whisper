extension ShortcutCapture {
    /// What the recorder does with one input.
    enum Decision: Equatable {
        /// Nothing to record yet.
        case pass
        /// The key needs a modifier: consume it and beep.
        case beep
        /// Escape: consume it and stop recording.
        case cancel
        /// Record this shortcut.
        case accept(Shortcut)
    }
}
