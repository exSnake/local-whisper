import SwiftUI
import Testing
@testable import Sottovoce

/// The permission views and the popover redraw on the state itself, so a grant or a new shortcut shows as
/// soon as it is read.
@MainActor
struct PermissionsSettingsViewTests {
    private let permissions = PermissionsService(
        microphoneStatus: { .denied },
        requestMicrophoneAccess: { false },
        isAccessibilityTrusted: { false }
    )

    private var recovery: PermissionRecovery {
        PermissionRecovery(
            permissions: permissions,
            isModelMissing: { false },
            loadModel: {},
            isShortcutActive: { false },
            startShortcut: { false }
        )
    }

    private let store = IsolatedDefaults()

    private var shortcuts: ShortcutController {
        ShortcutController(hotkeys: HotkeyManager(store: ShortcutStore(defaults: store.defaults)))
    }

    private var actions: PermissionActions {
        PermissionActions(permissions: permissions, openURL: { _ in }, promptForAccessibility: {})
    }

    private var popover: MenuBarView {
        MenuBarView(
            permissionStatus: permissions,
            recovery: recovery,
            permissions: actions,
            indicator: OverlayModel(),
            shortcuts: shortcuts,
            accessibilityName: .accessibility,
            updates: UpdateController(updater: FakeSoftwareUpdater()),
            copyToClipboard: { _ in .copied },
            checkForUpdates: {},
            openSettings: {},
            quit: {}
        )
    }

    private func observedTypes(of view: Any) -> [String] {
        Mirror(reflecting: view).children.map { String(describing: type(of: $0.value)) }
    }

    @Test func thePermissionsPaneObservesThePermissionsAndTheRecovery() {
        let view = PermissionsSettingsView(permissions: actions, permissionStatus: permissions, recovery: recovery, accessibilityName: .accessibility)

        #expect(observedTypes(of: view) == ["PermissionActions", "ObservedObject<PermissionsService>", "ObservedObject<PermissionRecovery>", "AccessibilityPermissionName"])
    }

    @Test(arguments: [
        (AccessibilityPermissionName.accessibility, "Accessibility"),
        (.deviceControlAndDataAccess, "Device Control and Data Access"),
    ])
    func thePermissionsPaneTitlesTheRowAsSystemSettingsDoes(_ name: AccessibilityPermissionName, _ title: String) {
        let view = PermissionsSettingsView(permissions: actions, permissionStatus: permissions, recovery: recovery, accessibilityName: name)

        #expect((view.body as? PermissionsPane)?.accessibilityTitle == title)
    }

    @Test func thePopoverObservesThePermissionsAndTheRecovery() {
        let view = popover

        let observed = observedTypes(of: view)
        #expect(observed.contains("ObservedObject<PermissionsService>"))
        #expect(observed.contains("ObservedObject<PermissionRecovery>"))
    }

    @Test func thePopoverObservesTheShortcutTheSettingsChange() {
        let view = popover

        #expect(observedTypes(of: view).contains("ObservedObject<ShortcutController>"))
    }

    @Test func thePopoverAndAboutObserveTheUpdater() {
        let about = AboutView(version: AppVersion(info: [:]), updates: UpdateController(updater: FakeSoftwareUpdater()))

        #expect(observedTypes(of: popover).contains("ObservedObject<UpdateController>"))
        #expect(observedTypes(of: about).contains("ObservedObject<UpdateController>"))
    }
}
