extension HotkeyMatcher {
    /// What `HotkeyMatcher.handle(_:)` decided for one tap event.
    struct Outcome: Equatable {
        /// Whether the event must be consumed, so that no other app sees it.
        let consumed: Bool
        /// The change of the hotkey state the event caused, if any.
        let transition: Transition?

        static let pass = Outcome(consumed: false, transition: nil)
        static let consume = Outcome(consumed: true, transition: nil)
    }
}
