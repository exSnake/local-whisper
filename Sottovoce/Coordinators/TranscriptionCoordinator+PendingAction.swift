import Foundation

extension TranscriptionCoordinator {
    /// Work requested while a recording was still starting, carried out once it has started.
    /// A stop carries the destination read when it was first requested.
    enum PendingAction {
        case stop(CapturedDestination)
        case cancel
    }
}
