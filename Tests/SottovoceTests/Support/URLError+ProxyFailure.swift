import Foundation

extension URLError {
    /// A connection failure whose URL, description and underlying error all name the proxy `host`.
    static func proxyFailure(through host: String) -> URLError {
        let url = URL(string: "http://\(host):8080/model")!
        return URLError(.cannotConnectToHost, userInfo: [
            NSURLErrorFailingURLErrorKey: url,
            NSURLErrorFailingURLStringErrorKey: url.absoluteString,
            NSLocalizedDescriptionKey: "Could not connect to the proxy \(host)",
            NSUnderlyingErrorKey: NSError(domain: host, code: 1)
        ])
    }
}
