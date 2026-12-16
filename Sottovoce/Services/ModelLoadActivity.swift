/// What a load attempt reports while it runs: the model it is loading and whether that model's files are
/// arriving from the network.
struct ModelLoadActivity: Equatable, Sendable {
    let modelID: String
    let isDownloading: Bool
}
