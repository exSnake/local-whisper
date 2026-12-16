/// Asks for the permissions missing at launch, one system prompt at a time, once per launch.
@MainActor
final class LaunchPermissionRequest {
    private let permissions: PermissionsService
    private let promptForAccessibility: () -> Void
    private var hasRun = false

    /// `promptForAccessibility` shows the system Accessibility prompt.
    init(permissions: PermissionsService, promptForAccessibility: @escaping () -> Void) {
        self.permissions = permissions
        self.promptForAccessibility = promptForAccessibility
    }

    /// Checks both permissions, asking for Microphone when undecided, then shows the Accessibility
    /// prompt when the app is not trusted. Calls after the first do nothing.
    func run() async {
        guard !hasRun else { return }
        hasRun = true
        await permissions.checkAllPermissions()
        if !permissions.accessibilityGranted {
            promptForAccessibility()
        }
    }
}
