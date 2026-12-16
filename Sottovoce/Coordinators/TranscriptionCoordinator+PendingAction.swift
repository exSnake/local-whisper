import Foundation

extension TranscriptionCoordinator {
    /// Work requested while a recording was still starting, carried out once it has started.
    enum PendingAction {
        case stop
        case cancel
    }
}
