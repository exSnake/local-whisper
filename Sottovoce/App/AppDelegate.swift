import AppKit
import SwiftUI
import Combine

@MainActor
class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var appState: AppState { AppState.shared }
    private let hotkeyManager = HotkeyManager.shared
    private var cancellables = Set<AnyCancellable>()
    private var overlayController: OverlayController?
    private var hotkeyGestures: HotkeyGestureController?

    func applicationWillFinishLaunching(_ notification: Notification) {
        LegacySettingsMigration.runIfNeeded()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Hide dock icon - menu bar only app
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
        // Create status item with variable length to fit the icon
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        
        if let button = statusItem.button {
            button.image = MenuBarGlyph.templateImage()
            button.contentTintColor = .systemYellow // Yellow = loading
            button.action = #selector(togglePopover)
            button.target = self
        }
        
        // Create popover with SwiftUI view
        popover = NSPopover()
        popover.contentSize = NSSize(width: 320, height: 420)
        popover.behavior = .transient
        popover.contentViewController = NSHostingController(
            rootView: MenuBarView()
                .environmentObject(appState)
        )
        
        print("[AppDelegate] Menu bar setup complete")
        
        // Listen for settings notification
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleShowSettings),
            name: NSNotification.Name("ShowSettings"),
            object: nil
        )
    }
    
    @objc private func handleShowSettings() {
        showSettings()
    }
    
    /// Observe app state changes and update the menu bar icon
    private func setupStateObserver() {
        // Observe transcription state
        appState.$transcriptionState
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in
                self?.updateStatusIcon()
            }
            .store(in: &cancellables)
        
        // Observe model loaded state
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
    
    private var settingsWindow: NSWindow?
    
    func showSettings() {
        print("[AppDelegate] showSettings called")
        
        // Close the popover first
        popover.performClose(nil)
        
        if let window = settingsWindow, window.isVisible {
            print("[AppDelegate] Bringing existing settings window to front")
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }
        
        print("[AppDelegate] Creating new settings window")
        let settingsView = SettingsView()
            .environmentObject(appState)
        
        // Default size to comfortably show all content (model grid, vocabulary list, etc.)
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 800, height: 1200),
            styleMask: [.titled, .closable, .resizable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Sottovoce Settings"
        window.minSize = NSSize(width: 600, height: 500)
        window.contentViewController = NSHostingController(rootView: settingsView)
        window.center()
        window.makeKeyAndOrderFront(nil)
        window.isReleasedWhenClosed = false
        
        self.settingsWindow = window
        NSApp.activate(ignoringOtherApps: true)
        print("[AppDelegate] Settings window should be visible now")
    }
    
    private func setupGlobalShortcut() {
        // Load saved hotkey or use default (Cmd+Shift+Space)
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
        
        // Start after a short delay to allow permissions to be checked
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
            self?.hotkeyManager.start()
        }
    }
    
    private func initializeServices() async {
        log("[AppDelegate] initializeServices() called")
        
        // Check permissions first
        await appState.permissionsService.checkAllPermissions()
        log("[AppDelegate] Permissions checked - Mic: \(appState.permissionsService.microphoneGranted), Accessibility: \(appState.permissionsService.accessibilityGranted)")
        
        // Load whisper model in background (use the user's selected model)
        if appState.permissionsService.microphoneGranted {
            log("[AppDelegate] 🚀 Starting model load: \(appState.selectedModel)")
            await appState.transcriptionService.loadModel(modelName: appState.selectedModel)
            // Update model loaded state after loading completes
            appState.isModelLoaded = await appState.transcriptionService.isModelLoaded
            log("[AppDelegate] ✅ Model load complete - isModelLoaded: \(appState.isModelLoaded)")
        } else {
            log("[AppDelegate] ⚠️ Skipping model load - microphone permission not granted")
        }
    }
    
    /// Log to both console and file for debugging
    private func log(_ message: String) {
        print(message)
        let logFile = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Logs/Sottovoce.log")
        let timestamp = ISO8601DateFormatter().string(from: Date())
        let logMessage = "[\(timestamp)] \(message)\n"
        if let data = logMessage.data(using: .utf8) {
            if FileManager.default.fileExists(atPath: logFile.path) {
                if let handle = try? FileHandle(forWritingTo: logFile) {
                    handle.seekToEndOfFile()
                    handle.write(data)
                    handle.closeFile()
                }
            } else {
                try? data.write(to: logFile)
            }
        }
    }
    
    func applicationWillTerminate(_ notification: Notification) {
        hotkeyManager.stop()
    }
}
