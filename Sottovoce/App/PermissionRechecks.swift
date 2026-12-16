import AppKit
import Combine

/// Checks the permissions again each time the app becomes active or one of its windows becomes key,
/// which covers the return from System Settings and the opening of Settings or the popover.
@MainActor
final class PermissionRechecks {
    private var cancellables = Set<AnyCancellable>()

    /// `center` posts the app and window notifications; `recheck` reads the permissions again.
    init(center: NotificationCenter, recheck: @escaping () -> Void) {
        Publishers.Merge(
            center.publisher(for: NSApplication.didBecomeActiveNotification),
            center.publisher(for: NSWindow.didBecomeKeyNotification)
        )
        .sink { _ in recheck() }
        .store(in: &cancellables)
    }
}
