import ApplicationServices
import Testing
@testable import Sottovoce

@MainActor
struct DeliveryDestinationTests {
    @Test func sameApplicationAndElementReadTwiceIsTheSameDestination() {
        #expect(DeliveryDestination.fixture(app: 100, element: 1).isSame(as: .fixture(app: 100, element: 1)))
    }

    @Test func anotherApplicationIsAnotherDestination() {
        #expect(!DeliveryDestination.fixture(app: 100, element: 1).isSame(as: .fixture(app: 200, element: 1)))
    }

    @Test func anotherFocusedElementIsAnotherDestination() {
        #expect(!DeliveryDestination.fixture(app: 100, element: 1).isSame(as: .fixture(app: 100, element: 2)))
    }

    @Test(arguments: [(1 as pid_t?, nil as pid_t?), (nil, 1), (nil, nil)])
    func unreadableElementLeavesTheApplicationToDecide(intended: pid_t?, current: pid_t?) {
        #expect(DeliveryDestination.fixture(app: 100, element: intended).isSame(as: .fixture(app: 100, element: current)))
        #expect(!DeliveryDestination.fixture(app: 100, element: intended).isSame(as: .fixture(app: 200, element: current)))
    }

    @Test func capturedDestinationNoticesAFocusChange() {
        let probe = FakeDestinationProbe(destination: .fixture(app: 100, element: 1))
        let captured = CapturedDestination(probe: probe)
        #expect(captured.isUnchanged())

        probe.destination = .fixture(app: 100, element: 2)

        #expect(!captured.isUnchanged())
    }
}
