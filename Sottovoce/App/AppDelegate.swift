import AppKit
import SwiftUI
import Combine

@MainActor
class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var appState: AppState { AppState.shared }
    private let hotkeyManager = HotkeyManager.shared
    private let diagnostics = DiagnosticLog.app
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
        NSApp.setActivationPolicy(.accessory)
        
        setupMenuBar()
        setupGlobalShortcut()
        setupStateObserver()
        
        overlayController = OverlayController(appState: appState)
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
                openSettings: { [weak self] in self?.showSettings() },
                quit: { NSApplication.shared.terminate(nil) }
            )
            .environmentObject(appState)
        )
        
        print("[AppDelegate] Menu bar setup complete")
    }
    
    private func setupStateObserver() {
        appState.$transcriptionState
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in
                self?.updateStatusIcon()
            }
            .store(in: &cancellables)
        
        appState.$isModelLoaded
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.updateStatusIcon()
            }
            .store(in: &cancellables)
    }
    
    /// Update the menu bar glyph tint based on current state; idle with a loaded model uses the system tint
    private func updateStatusIcon() {
        let tint: NSColor?
        
        switch appState.transcriptionState {
        case .recording:
            tint = .systemRed
        case .transcribing:
            tint = .systemBlue
        case .idle:
            tint = appState.isModelLoaded ? nil : .systemYellow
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
    
    private lazy var permissionActions = PermissionActions(permissions: appState.permissionsService)
    
    private lazy var settingsWindowController = SettingsWindowController(
        makeWindow: { [appState, permissionActions] in
            SettingsWindowController.makeStandardWindow(
                content: SettingsView(permissions: permissionActions).environmentObject(appState)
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
        hotkeyManager.loadSavedHotkey()
        
        let gestures = HotkeyGestureController(appState: appState)
        gestures.start()
        hotkeyGestures = gestures
        
        hotkeyManager.onKeyDown = { [weak gestures, hotkeyManager] in
            Task { @MainActor in
                gestures?.hotkeyPressed(modifierOnly: hotkeyManager.keyCode == nil)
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
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
            self?.hotkeyManager.start()
        }
    }
    
    private func initializeServices() async {
        diagnostics.report("[AppDelegate] initializeServices() called")
        
        await appState.permissionsService.checkAllPermissions()
        diagnostics.report("[AppDelegate] Permissions checked - Mic: \(appState.permissionsService.microphoneGranted), Accessibility: \(appState.permissionsService.accessibilityGranted)")
        
        if appState.permissionsService.microphoneGranted {
            diagnostics.report("[AppDelegate] 🚀 Starting model load: \(appState.selectedModel)")
            await appState.transcriptionService.loadModel(modelName: appState.selectedModel)
            appState.isModelLoaded = await appState.transcriptionService.isModelLoaded
            diagnostics.report("[AppDelegate] ✅ Model load complete - isModelLoaded: \(appState.isModelLoaded)")
        } else {
            diagnostics.report("[AppDelegate] ⚠️ Skipping model load - microphone permission not granted")
        }
    }
    
    func applicationWillTerminate(_ notification: Notification) {
        hotkeyManager.stop()
    }
}
