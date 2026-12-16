import Foundation

struct FakeError: LocalizedError {
    let message: String

    var errorDescription: String? { message }
}
