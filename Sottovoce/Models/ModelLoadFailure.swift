/// A load that ended with no model in memory: the requested model failed to load, and so did the
/// fallback model loaded in its place.
struct ModelLoadFailure: Equatable, Sendable {
    /// The display name of the model that was asked for.
    let modelName: String
    /// The display name of the fallback model.
    let fallbackName: String

    /// The failure in a sentence for the user.
    var message: String {
        "Could not load \(modelName) or \(fallbackName)."
    }
}
