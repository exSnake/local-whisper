extension HotkeyMatcher {
    /// A change of the hotkey state caused by a tap event, named after the path that caused it.
    enum Transition: Equatable {
        case keyPressed
        case keyReleased
        /// The shortcut's modifiers were released while its key was still down.
        case keyModifiersReleased
        case globePressed
        case globeReleased
        case chordPressed
        case chordReleased
        case chordCancelledByKey
        case chordCancelledByModifier

        var callback: Callback {
            switch self {
            case .keyPressed, .globePressed, .chordPressed:
                return .down
            case .keyReleased, .keyModifiersReleased, .globeReleased, .chordReleased:
                return .up
            case .chordCancelledByKey, .chordCancelledByModifier:
                return .cancel
            }
        }
    }
}
