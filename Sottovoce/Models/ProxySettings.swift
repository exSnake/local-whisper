/// The proxy that model downloads go through, as the user set it.
struct ProxySettings: Equatable {
    var isEnabled: Bool
    var host: String
    var port: String
    var type: AppState.ProxyType
}
