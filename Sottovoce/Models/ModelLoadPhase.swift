/// What the model controller is doing with the engine's model.
enum ModelLoadPhase: Equatable, Sendable {
    /// No load runs.
    case idle
    /// `model` is loading from disk, or its download has not reported yet.
    case loading(ModelOption)
    /// `model`'s files are arriving from the network, with the load at `progress` from 0 to 1.
    case downloading(ModelOption, progress: Double)
}
