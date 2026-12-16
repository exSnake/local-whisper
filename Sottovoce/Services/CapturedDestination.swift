/// The destination read when a recording stops, compared with where text would land now.
@MainActor
final class CapturedDestination {
    private let probe: any DestinationProbe
    private let intended: DeliveryDestination

    /// Reads the intended destination from `probe` immediately.
    init(probe: any DestinationProbe) {
        self.probe = probe
        intended = probe.current()
    }

    /// Whether text delivered now would still land where it was meant to.
    func isUnchanged() -> Bool {
        probe.current().isSame(as: intended)
    }
}
