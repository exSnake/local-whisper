@testable import Sottovoce

/// An environment kept in memory, so tests never change the variables of the test process.
final class EnvironmentSpy: EnvironmentWriting {
    private(set) var variables: [String: String]

    init(_ variables: [String: String] = [:]) {
        self.variables = variables
    }

    func set(_ name: String, to value: String) {
        variables[name] = value
    }

    func unset(_ name: String) {
        variables[name] = nil
    }
}
