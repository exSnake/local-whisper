/// The proxy scheme, saved by its raw value.
enum ProxyType: String, CaseIterable {
    case http = "HTTP"
    case https = "HTTPS"
    case socks5 = "SOCKS5"
}
