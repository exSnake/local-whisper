@testable import Sottovoce

/// Loads `model` for any id after reporting scripted progress, as a download when told so, failing for the ids it is told to and
/// holding loads at an optional gate.
actor FakeParakeetLoader {
    nonisolated let model = FakeParakeetModel()
    private var failingIDs: Set<String> = []
    private var gate: Gate?
    private var progress: [Double] = []
    private var isDownload = false
    private(set) var requestedIDs: [String] = []

    func fail(for id: String) {
        failingIDs.insert(id)
    }

    func hold(at gate: Gate) {
        self.gate = gate
    }

    func report(_ progress: [Double], asDownload isDownload: Bool = false) {
        self.progress = progress
        self.isDownload = isDownload
    }

    nonisolated func load(_ id: String, progress report: @Sendable (Double, Bool) -> Void) async throws -> any LoadedParakeetModel {
        let (gate, fails, progress, isDownload) = await request(id)
        progress.forEach { report($0, isDownload) }
        if let gate {
            await gate.pass()
        }
        if fails {
            throw FakeError(message: "No model named \(id)")
        }
        return model
    }

    private func request(_ id: String) -> (Gate?, Bool, [Double], Bool) {
        requestedIDs.append(id)
        return (gate, failingIDs.contains(id), progress, isDownload)
    }
}
