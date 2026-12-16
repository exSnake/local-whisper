/// Exposes the user's proxy to network code through the conventional proxy environment variables.
struct ProxyEnvironment {
    private let environment: any EnvironmentWriting
    private let console: (String) -> Void

    /// `console` receives one line naming the proxy type after each change.
    init(environment: any EnvironmentWriting, console: @escaping (String) -> Void) {
        self.environment = environment
        self.console = console
    }

    /// Sets the variables for `proxy` when it is enabled with a host and a port, and removes every
    /// proxy variable otherwise. Variables set for an earlier proxy type are kept until the proxy is disabled.
    func apply(_ proxy: ProxySettings) {
        if proxy.isEnabled && !proxy.host.isEmpty && !proxy.port.isEmpty {
            let proxyURL: String
            switch proxy.type {
            case .http:
                proxyURL = "http://\(proxy.host):\(proxy.port)"
                environment.set("HTTP_PROXY", to: proxyURL)
                environment.set("http_proxy", to: proxyURL)
            case .https:
                proxyURL = "http://\(proxy.host):\(proxy.port)"
                environment.set("HTTPS_PROXY", to: proxyURL)
                environment.set("https_proxy", to: proxyURL)
                environment.set("HTTP_PROXY", to: proxyURL)
                environment.set("http_proxy", to: proxyURL)
            case .socks5:
                proxyURL = "socks5://\(proxy.host):\(proxy.port)"
                environment.set("ALL_PROXY", to: proxyURL)
                environment.set("all_proxy", to: proxyURL)
            }
            console("[ProxyEnvironment] Proxy configured: \(proxy.type.rawValue)")
        } else {
            for name in ["HTTP_PROXY", "http_proxy", "HTTPS_PROXY", "https_proxy", "ALL_PROXY", "all_proxy"] {
                environment.unset(name)
            }
            console("[ProxyEnvironment] Proxy disabled")
        }
    }
}
