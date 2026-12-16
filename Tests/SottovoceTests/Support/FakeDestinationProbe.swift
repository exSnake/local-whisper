@testable import Sottovoce

/// Answers every read with `destination`, which a test moves to simulate a focus change.
@MainActor
final class FakeDestinationProbe: DestinationProbe {
    var destination: DeliveryDestination

    init(destination: DeliveryDestination = .fixture(app: 100, element: 1)) {
        self.destination = destination
    }

    func current() -> DeliveryDestination {
        destination
    }
}
