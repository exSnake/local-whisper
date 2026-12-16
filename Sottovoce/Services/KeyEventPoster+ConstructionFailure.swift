extension KeyEventPoster {
    /// The event of a pair that could not be built.
    enum ConstructionFailure: Error, Equatable {
        case keyDown
        case keyUp
    }
}
