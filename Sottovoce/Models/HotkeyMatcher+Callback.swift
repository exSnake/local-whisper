extension HotkeyMatcher {
    /// The hotkey callback a transition fires.
    enum Callback: Equatable {
        case down
        case up
        /// A held modifier-only shortcut turned out to be the start of another shortcut,
        /// or a held hotkey was interrupted by a shortcut capture or a new shortcut.
        case cancel
    }
}
