/// Main-actor calls received by synchronous fakes, in the order they arrived.
@MainActor
final class EventRecorder {
    private(set) var events: [String] = []

    func record(_ event: String) {
        events.append(event)
    }
}
