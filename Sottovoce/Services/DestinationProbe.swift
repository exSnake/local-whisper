/// Reads where text would land if it were delivered now.
@MainActor
protocol DestinationProbe {
    func current() -> DeliveryDestination
}
