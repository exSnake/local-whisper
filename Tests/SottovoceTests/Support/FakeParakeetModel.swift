@testable import Sottovoce

/// A Parakeet model that answers with scripted text and records what it was asked to decode.
actor FakeParakeetModel: LoadedParakeetModel {
    struct Call: Equatable {
        let sampleCount: Int
        let vocabulary: [String]
    }

    private var text = "  ciao mondo \n"
    private var gate: Gate?
    private(set) var calls: [Call] = []

    func respond(with text: String) {
        self.text = text
    }

    func hold(at gate: Gate) {
        self.gate = gate
    }

    func transcribe(_ samples: [Float], vocabulary: [String]) async throws -> String {
        calls.append(Call(sampleCount: samples.count, vocabulary: vocabulary))
        if let gate {
            await gate.pass()
        }
        return text
    }
}
