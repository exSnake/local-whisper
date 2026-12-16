import Foundation
@testable import Sottovoce

/// Loads `model` for any id, failing for the ids it is told to and holding loads at an optional gate.
actor FakeWhisperLoader {
    nonisolated let model = FakeWhisperModel()
    private var failingIDs: Set<String> = []
    private var gate: Gate?
    private(set) var requestedIDs: [String] = []

    func fail(for id: String) {
        failingIDs.insert(id)
    }

    func hold(at gate: Gate) {
        self.gate = gate
    }

    nonisolated func load(_ id: String) async throws -> any LoadedWhisperModel {
        let (gate, fails) = await request(id)
        if let gate {
            await gate.pass()
        }
        if fails {
            throw FakeError(message: "No model named \(id)")
        }
        return model
    }

    private func request(_ id: String) -> (Gate?, Bool) {
        requestedIDs.append(id)
        return (gate, failingIDs.contains(id))
    }
}
