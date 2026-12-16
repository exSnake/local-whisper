/// Describes the proxy that model downloads will use, for the console. The lines name each proxy and
/// leave out its address, port and credentials.
enum ProxyDiagnostics {
    private static let environmentNames = ["HTTP_PROXY", "HTTPS_PROXY", "http_proxy", "https_proxy", "ALL_PROXY", "NO_PROXY"]

    /// One line for each proxy variable set in `environment` and each proxy enabled in `system`, the
    /// dictionary of `CFNetworkCopySystemProxySettings`, or one line saying the connection is direct.
    static func lines(environment: [String: String], system: [String: Any]) -> [String] {
        var lines = environmentNames
            .filter { environment[$0] != nil }
            .map { "[ProxyDiagnostics] Environment variable \($0) is set" }
        if system["HTTPEnable"] as? Int == 1 {
            lines.append("[ProxyDiagnostics] System HTTP proxy is enabled")
        }
        if system["HTTPSEnable"] as? Int == 1 {
            lines.append("[ProxyDiagnostics] System HTTPS proxy is enabled")
        }
        if system["ProxyAutoConfigEnable"] as? Int == 1 {
            lines.append("[ProxyDiagnostics] System proxy auto-configuration is enabled")
        }
        return lines.isEmpty ? ["[ProxyDiagnostics] No proxy configured"] : lines
    }
}
