extension HotkeyMatcher {
    /// A change of the hotkey state caused by a tap event, named after the path that caused it.
    enum Transition: Equatable {
        case keyPressed
        case keyReleased
        /// The shortcut's modifiers were released while its key was still down.
        case keyModifiersReleased
        case globePressed
        case globeReleased
        /// One of the shortcut's modifiers was released while Fn was still down.
        case globeModifiersReleased
        /// Another modifier was pressed while the Globe shortcut was held.
        case globeCancelledByModifier
        case chordPressed
        case chordReleased
        case chordCancelledByKey
        case chordCancelledByModifier
        /// A key was pressed after a modifier-only shortcut was released, before it was pressed again.
        case chordTapInterruptedByKey

        var callback: Callback {
            switch self {
            case .keyPressed, .globePressed, .chordPressed:
                return .down
            case .keyReleased, .keyModifiersReleased, .globeReleased, .globeModifiersReleased, .chordReleased:
                return .up
            case .globeCancelledByModifier, .chordCancelledByKey, .chordCancelledByModifier, .chordTapInterruptedByKey:
                return .cancel
            }
        }
    }
}
