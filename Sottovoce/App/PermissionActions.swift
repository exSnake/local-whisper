import AppKit
@preconcurrency import ApplicationServices

/// The commands offered next to each permission: ask for a grant, or check every permission again.
@MainActor
struct PermissionActions {
    /// Opens the Microphone pane of System Settings.
    let grantMicrophone: () -> Void
    /// Shows the system prompt that leads to the Accessibility pane of System Settings.
    let grantAccessibility: () -> Void
    /// Checks every permission again and publishes the result on the permissions service.
    let refresh: () async -> Void
    /// Checks every permission, asking for Microphone and then Accessibility when missing. Asks once per launch.
    let askAtLaunch: () async -> Void

    /// `openURL` opens a System Settings link and `promptForAccessibility` shows the Accessibility prompt.
    init(
        permissions: PermissionsService,
        openURL: @escaping (URL) -> Void = { NSWorkspace.shared.open($0) },
        promptForAccessibility: @escaping () -> Void = PermissionActions.showAccessibilityPrompt
    ) {
        grantMicrophone = {
            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone") {
                openURL(url)
            }
        }
        grantAccessibility = promptForAccessibility
        refresh = { await permissions.checkAllPermissions() }
        let launchRequest = LaunchPermissionRequest(permissions: permissions, promptForAccessibility: promptForAccessibility)
        askAtLaunch = { await launchRequest.run() }
    }

    private nonisolated static func showAccessibilityPrompt() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        AXIsProcessTrustedWithOptions(options)
    }
}
