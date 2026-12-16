import Foundation

/// Turns recorded speech into text with a model it loads on request.
///
/// An engine holds at most one model. Models are named by ids the engine understands; the catalog of
/// ids offered to the user and the default among them are supplied to callers separately.
protocol TranscriptionEngine: Actor {
    /// Whether a model is in memory and ready to transcribe.
    var isModelLoaded: Bool { get }

    /// The id of the model in memory, or nil when none is. It can differ from the id last asked for
    /// when the engine fell back to another model.
    var loadedModelID: String? { get }

    /// Progress of every load from 0 to 1, ending at 0 when a load fails. Meant for a single consumer;
    /// the stream never finishes.
    nonisolated var loadProgress: AsyncStream<Double> { get }

    /// The attempts of the running load, a fallback included. Each attempt starts with its model and no
    /// download, reports a download while that model's files arrive from the network, and ends with no
    /// download. Meant for a single consumer; the stream never finishes.
    nonisolated var loadActivity: AsyncStream<ModelLoadActivity> { get }

    /// Loads the model named `id`, downloading it first when needed, and returns once the load has ended
    /// whatever its outcome. Ignored while a model is loaded or another load runs.
    func loadModel(id: String) async

    /// Releases the model in memory, reporting no model from the moment it is called. A load already
    /// running is not interrupted.
    func unloadModel() async

    /// The text spoken in `request`, trimmed of surrounding whitespace.
    /// Throws when no model is loaded or the audio is too short.
    func transcribe(_ request: TranscriptionRequest) async throws -> String
}
