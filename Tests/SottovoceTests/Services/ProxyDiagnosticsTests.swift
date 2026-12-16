import Testing
@testable import Sottovoce

struct ProxyDiagnosticsTests {
    private let secret = "SENTINEL-7f3a"

    @Test func namesEachProxyWithoutItsAddress() {
        let lines = ProxyDiagnostics.lines(
            environment: [
                "HTTPS_PROXY": "http://user:\(secret)@\(secret).test:8080",
                "ALL_PROXY": "socks5://\(secret).test:1080",
            ],
            system: [
                "HTTPProxy": "\(secret).test", "HTTPPort": 3128, "HTTPEnable": 1,
                "HTTPSProxy": "\(secret).test", "HTTPSPort": 3129, "HTTPSEnable": 1,
                "ProxyAutoConfigURLString": "http://\(secret).test/proxy.pac", "ProxyAutoConfigEnable": 1,
            ]
        )

        #expect(lines.count == 5)
        #expect(lines.contains { $0.contains("HTTPS_PROXY") })
        #expect(lines.contains { $0.contains("ALL_PROXY") })
        #expect(lines.allSatisfy { !$0.contains(secret) })
    }

    @Test func disabledSystemProxiesAreLeftOut() {
        let lines = ProxyDiagnostics.lines(
            environment: [:],
            system: ["HTTPProxy": "\(secret).test", "HTTPPort": 3128, "HTTPEnable": 0]
        )
        #expect(lines == ["[ProxyDiagnostics] No proxy configured"])
    }
}
