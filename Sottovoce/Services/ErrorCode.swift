import Foundation

/// The domain and code of an error, for diagnostics. An error's description and user info can carry URLs,
/// proxy addresses and paths, so a diagnostic line names an error only through this.
struct ErrorCode: CustomStringConvertible, Sendable {
    let domain: String
    let code: Int

    init(_ error: any Error) {
        let bridged = error as NSError
        domain = bridged.domain
        code = bridged.code
    }

    var description: String {
        "\(domain) \(code)"
    }
}
