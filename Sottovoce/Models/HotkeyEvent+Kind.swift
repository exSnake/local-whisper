extension HotkeyEvent {
    /// The tap event types the matcher follows.
    enum Kind: Equatable {
        case keyDown
        case keyUp
        /// A modifier key went down or up.
        case flagsChanged
    }
}
