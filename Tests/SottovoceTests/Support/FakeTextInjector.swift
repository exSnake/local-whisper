@testable import Sottovoce

actor FakeTextInjector: TextInjecting, MainExecutorActor {
    struct Injection: Equatable {
        let text: String
        let useClipboardFallback: Bool
        let useSimulateKeypresses: Bool
    }

    private let log: CallLog
    private var error: Error?
    private(set) var injections: [Injection] = []

    init(log: CallLog) {
        self.log = log
    }

    func fail(with error: Error) {
        self.error = error
    }

    func injectText(_ text: String, useClipboardFallback: Bool, useSimulateKeypresses: Bool) async throws {
        await log.record("inject")
        if let error {
            throw error
        }
        injections.append(Injection(text: text, useClipboardFallback: useClipboardFallback, useSimulateKeypresses: useSimulateKeypresses))
    }
}
