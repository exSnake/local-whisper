import Foundation

/// Sets and removes environment variables of the running process.
protocol EnvironmentWriting {
    /// Set `name` to `value`, replacing any previous value.
    func set(_ name: String, to value: String)
    /// Remove `name`.
    func unset(_ name: String)
}
