import AppKit
import SwiftUI
import Combine

@MainActor
class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var dependencies: AppDependencies!
    private var cancellables = Set<AnyCancellable>()
    private var overlayController: OverlayController?
    private var hotkeyGestures: HotkeyGestureController?
    private var permissionRechecks: PermissionRechecks?

    func applicationWillFinishLaunching(_ notification: Notification) {
        LegacySettingsMigration.runIfNeeded(
            into: .standard,
            legacyDomains: LegacySettingsMigration.legacyDomains(runsInBundle: Bundle.main.bundleIdentifier != nil)
        )
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        dependencies = AppDependencies(
            defaults: .standard,
            environment: ProcessEnvironment(),
            log: .app,
            systemMajorVersion: ProcessInfo.processInfo.operatingSystemVersion.majorVersion,
            updater: SparkleUpdater(bundle: .main)
        )
        NSApp.setActivationPolicy(.accessory)
        
        let formatter = ShortcutFormatter()
        let overlayController = OverlayController(
            session: dependencies.session,
            commands: dependencies.coordinator,
            levels: dependencies.audioService.levelStream,
            preferences: dependencies.preferences,
            shortcutKeycaps: { [hotkeyManager = dependencies.hotkeyManager] in formatter.keycaps(of: hotkeyManager.shortcut) }
        )
        self.overlayController = overlayController

        setupMenuBar(indicator: overlayController.model)
        setupGlobalShortcut()
        setupStateObserver()
        overlayController.start()
        permissionRechecks = PermissionRechecks(center: .default) { [permissionsService = dependencies.permissionsService] in
            permissionsService.recheck()
        }
        
        Task {
            await initializeServices()
        }
        
        print("[AppDelegate] App launched")
    }
    
    private func setupMenuBar(indicator: OverlayModel) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        
        if let button = statusItem.button {
            button.image = MenuBarGlyph.templateImage()
            button.action = #selector(togglePopover)
            button.target = self
        }
        
        let content = NSHostingController(
            rootView: MenuBarView(
                permissionStatus: dependencies.permissionsService,
                recovery: dependencies.permissionRecovery,
                permissions: permissionActions,
                indicator: indicator,
                shortcuts: shortcutController,
                accessibilityName: dependencies.accessibilityPermissionName,
                updates: dependencies.updates,
                copyToClipboard: { [clipboard = dependencies.clipboard] in CopyFeedback(writing: $0, to: clipboard) },
                checkForUpdates: { [weak self] in self?.checkForUpdates() },
                openSettings: { [weak self] in self?.showSettings() },
                quit: { NSApplication.shared.terminate(nil) }
            )
            .environmentObject(dependencies.session)
            .environmentObject(dependencies.preferences)
            .environmentObject(dependencies.modelController)
        )
        content.sizingOptions = .preferredContentSize
        popover = NSPopover()
        popover.behavior = .transient
        popover.contentViewController = content
        
        print("[AppDelegate] Menu bar setup complete")
    }
    
    private func setupStateObserver() {
        Publishers.MergeMany(
            dependencies.session.objectWillChange.eraseToAnyPublisher(),
            dependencies.modelController.objectWillChange.eraseToAnyPublisher(),
            dependencies.permissionsService.objectWillChange.eraseToAnyPublisher(),
            dependencies.permissionRecovery.objectWillChange.eraseToAnyPublisher(),
            dependencies.preferences.objectWillChange.eraseToAnyPublisher()
        )
        .receive(on: DispatchQueue.main)
        .sink { [weak self] _ in self?.updateStatusIcon() }
        .store(in: &cancellables)
        updateStatusIcon()
    }
    
    private func updateStatusIcon() {
        guard let button = statusItem.button else { return }
        let status = MenuBarStatus(
            session: dependencies.session,
            models: dependencies.modelController,
            preferences: dependencies.preferences,
            permissions: dependencies.permissionsService,
            recovery: dependencies.permissionRecovery,
            accessibilityName: dependencies.accessibilityPermissionName
        )
        GlyphAppearance(tone: status.tone).apply(to: button, accessibilityLabel: status.accessibilityLabel)
    }
    
    @objc private func togglePopover() {
        if let button = statusItem.button {
            if popover.isShown {
                popover.performClose(nil)
            } else {
                dependencies.permissionsService.recheck()
                popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
                NSApp.activate(ignoringOtherApps: true)
            }
        }
    }
    
    private lazy var permissionActions = PermissionActions(permissions: dependencies.permissionsService)
    
    private lazy var shortcutController = ShortcutController(hotkeys: dependencies.hotkeyManager)

    private lazy var settingsWindowController = SettingsWindowController(
        makeWindow: { [dependencies, permissionActions, shortcutController] in
            SettingsWindowController.makeStandardWindow(
                content: SettingsView(
                    permissions: permissionActions,
                    permissionStatus: dependencies.permissionsService,
                    recovery: dependencies.permissionRecovery,
                    shortcuts: shortcutController,
                    accessibilityName: dependencies.accessibilityPermissionName,
                    version: AppVersion(info: Bundle.main.infoDictionary ?? [:]),
                    updates: dependencies.updates
                )
                .environmentObject(dependencies.session)
                .environmentObject(dependencies.preferences)
                .environmentObject(dependencies.modelController)
            )
        },
        activateApp: { NSApp.activate(ignoringOtherApps: true) }
    )
    
    func showSettings() {
        print("[AppDelegate] showSettings called")
        popover.performClose(nil)
        settingsWindowController.show()
    }
    
    private func checkForUpdates() {
        popover.performClose(nil)
        dependencies.updates.checkNow()
    }
    
    private func setupGlobalShortcut() {
        let hotkeyManager = dependencies.hotkeyManager
        hotkeyManager.loadSavedHotkey()
        
        let gestures = HotkeyGestureController(session: dependencies.session, commands: dependencies.coordinator)
        gestures.start()
        hotkeyGestures = gestures
        
        hotkeyManager.onKeyDown = { [weak gestures, weak hotkeyManager] in
            Task { @MainActor in
                guard let gestures, let hotkeyManager else { return }
                gestures.hotkeyPressed(modifierOnly: hotkeyManager.keyCode == nil)
            }
        }
        
        hotkeyManager.onKeyUp = { [weak gestures] in
            Task { @MainActor in
                gestures?.hotkeyReleased()
            }
        }
        
        hotkeyManager.onCancel = { [weak gestures] in
            Task { @MainActor in
                gestures?.hotkeyInterrupted()
            }
        }
    }
    
    private func initializeServices() async {
        dependencies.log.report("[AppDelegate] initializeServices() called")
        
        await permissionActions.askAtLaunch()
        dependencies.log.report("[AppDelegate] Permissions checked - Mic: \(dependencies.permissionsService.microphoneGranted), Accessibility: \(dependencies.permissionsService.accessibilityGranted)")
        dependencies.permissionRecovery.begin()
        
        await dependencies.modelController.loadAtLaunch(microphoneGranted: dependencies.permissionsService.microphoneGranted)
    }
    
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let coordinator = dependencies?.coordinator else { return .terminateNow }
        QuitGate(limit: .seconds(2)).run(
            { await coordinator.restoreSystemAudio() },
            then: { sender.reply(toApplicationShouldTerminate: true) }
        )
        return .terminateLater
    }
    
    func applicationWillTerminate(_ notification: Notification) {
        dependencies.hotkeyManager.stop()
    }
}
