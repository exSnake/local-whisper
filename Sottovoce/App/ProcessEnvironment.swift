import Foundation

/// The environment of the current process, written through `setenv` and `unsetenv`.
struct ProcessEnvironment: EnvironmentWriting {
    func set(_ name: String, to value: String) {
        setenv(name, value, 1)
    }

    func unset(_ name: String) {
        unsetenv(name)
    }
}
