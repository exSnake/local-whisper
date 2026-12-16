import Foundation

/// The appcast a bundled app reads its updates from, present only when the bundle is an app whose
/// Info.plist names a feed URL and the public key that verifies the updates.
struct UpdateFeed: Equatable {
    let url: URL

    /// `info` is the bundle's info dictionary and `bundleURL` its location.
    init?(info: [String: Any], bundleURL: URL) {
        guard bundleURL.pathExtension == "app",
              let key = info["SUPublicEDKey"] as? String, !key.isEmpty,
              let feed = info["SUFeedURL"] as? String,
              let url = URL(string: feed), url.scheme == "https"
        else { return nil }
        self.url = url
    }
}
