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

    func applicationWillFinishLaunching(_ notification: Notification) {
        LegacySettingsMigration.runIfNeeded(
            into: .standard,
            legacyDomains: LegacySettingsMigration.legacyDomains(runsInBundle: Bundle.main.bundleIdentifier != nil)
        )
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        dependencies = AppDependencies(defaults: .standard, environment: ProcessEnvironment(), log: .app)
        NSApp.setActivationPolicy(.accessory)
        
        setupMenuBar()
        setupGlobalShortcut()
        setupStateObserver()
        
        overlayController = OverlayController(
            session: dependencies.session,
            commands: dependencies.coordinator,
            levels: dependencies.audioService.levelStream,
            preferences: dependencies.preferences,
            shortcutLabel: { [hotkeyManager = dependencies.hotkeyManager] in hotkeyManager.shortcutString }
        )
        overlayController?.start()
        
        Task {
            await initializeServices()
        }
        
        print("[AppDelegate] App launched")
    }
    
    private func setupMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        
        if let button = statusItem.button {
            button.image = MenuBarGlyph.templateImage()
            button.contentTintColor = .systemYellow
            button.action = #selector(togglePopover)
            button.target = self
        }
        
        popover = NSPopover()
        popover.contentSize = NSSize(width: 320, height: 420)
        popover.behavior = .transient
        popover.contentViewController = NSHostingController(
            rootView: MenuBarView(
                permissions: permissionActions,
                permissionStatus: dependencies.permissionsService,
                shortcutLabel: { [hotkeyManager = dependencies.hotkeyManager] in hotkeyManager.shortcutString },
                copyToClipboard: { [clipboard = dependencies.clipboard] in _ = try? clipboard.write($0) },
                openSettings: { [weak self] in self?.showSettings() },
                quit: { NSApplication.shared.terminate(nil) }
            )
            .environmentObject(dependencies.session)
            .environmentObject(dependencies.preferences)
            .environmentObject(dependencies.modelController)
        )
        
        print("[AppDelegate] Menu bar setup complete")
    }
    
    private func setupStateObserver() {
        dependencies.session.$state
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in
                self?.updateStatusIcon()
            }
            .store(in: &cancellables)
        
        dependencies.modelController.$isModelLoaded
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.updateStatusIcon()
            }
            .store(in: &cancellables)
    }
    
    /// Update the menu bar glyph tint based on current state; idle with a loaded model uses the system tint
    private func updateStatusIcon() {
        let tint: NSColor?
        
        switch dependencies.session.state {
        case .recording:
            tint = .systemRed
        case .transcribing:
            tint = .systemBlue
        case .idle:
            tint = dependencies.modelController.isModelLoaded ? nil : .systemYellow
        case .error:
            tint = .systemOrange
        }
        
        statusItem.button?.contentTintColor = tint
    }
    
    @objc private func togglePopover() {
        if let button = statusItem.button {
            if popover.isShown {
                popover.performClose(nil)
            } else {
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
                    shortcuts: shortcutController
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
        
        // Delayed so the permission check at launch runs first.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak hotkeyManager] in
            hotkeyManager?.start()
        }
    }
    
    private func initializeServices() async {
        dependencies.log.report("[AppDelegate] initializeServices() called")
        
        await dependencies.permissionsService.checkAllPermissions()
        dependencies.log.report("[AppDelegate] Permissions checked - Mic: \(dependencies.permissionsService.microphoneGranted), Accessibility: \(dependencies.permissionsService.accessibilityGranted)")
        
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
