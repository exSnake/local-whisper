extension PostedKeyEvents {
    /// One thing a delivery did, in the order it happened.
    enum Step: Equatable {
        case key(Key)
        /// A blocking pause between key events.
        case pause(Duration)
        /// The cancellable wait before pasting.
        case wait(Duration)
    }
}
