import Foundation
@testable import Sottovoce

/// Loads `model` for any id after reporting scripted download progress, failing for the ids it is told to and
/// holding loads at an optional gate.
actor FakeWhisperLoader {
    nonisolated let model = FakeWhisperModel()
    private var failingIDs: Set<String> = []
    private var gate: Gate?
    private var progress: [Double] = []
    private(set) var requestedIDs: [String] = []

    func fail(for id: String) {
        failingIDs.insert(id)
    }

    func hold(at gate: Gate) {
        self.gate = gate
    }

    func report(_ progress: [Double]) {
        self.progress = progress
    }

    nonisolated func load(_ id: String, progress report: @Sendable (Double) -> Void) async throws -> any LoadedWhisperModel {
        let (gate, fails, progress) = await request(id)
        progress.forEach(report)
        if let gate {
            await gate.pass()
        }
        if fails {
            throw FakeError(message: "No model named \(id)")
        }
        return model
    }

    private func request(_ id: String) -> (Gate?, Bool, [Double]) {
        requestedIDs.append(id)
        return (gate, failingIDs.contains(id), progress)
    }
}
