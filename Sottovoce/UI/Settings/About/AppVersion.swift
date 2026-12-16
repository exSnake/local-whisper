/// The version shown in About, read from the bundle's Info.plist values.
struct AppVersion: Equatable {
    /// `Version 0.4.0 (12)`, `Version 0.4.0` without a build number, or `Development build` when the
    /// app runs outside a bundle.
    let text: String

    /// `info` is the bundle's info dictionary.
    init(info: [String: Any]) {
        let short = info["CFBundleShortVersionString"] as? String
        let build = info["CFBundleVersion"] as? String
        switch (short, build) {
        case let (short?, build?) where build != short:
            text = "Version \(short) (\(build))"
        case let (short?, _):
            text = "Version \(short)"
        default:
            text = "Development build"
        }
    }
}
