import AppKit
import Combine
import Foundation

/// The object graph of the app, built once at launch after the legacy settings are migrated.
/// It applies the proxy once at creation and again after every stored proxy edit.
@MainActor
final class AppDependencies {
    let log: DiagnosticLog
    let session: DictationSession
    let preferences: Preferences
    let permissionsService: PermissionsService
    let audioService: AudioCaptureService
    let modelController: ModelController
    let coordinator: TranscriptionCoordinator
    /// The one hotkey manager, reading and saving the shortcut in `defaults`. `AppDelegate` starts it
    /// and stops it when the app terminates.
    let hotkeyManager: HotkeyManager
    /// Starts the model load and the shortcut once the permission each one waits for is granted.
    /// `AppDelegate` begins it after the launch check of the permissions.
    let permissionRecovery: PermissionRecovery
    /// Writes the general pasteboard for the dictation paste and the menu's copy command.
    let clipboard: ClipboardWriter
    /// The name System Settings shows for the Accessibility permission on the running system.
    let accessibilityPermissionName: AccessibilityPermissionName
    /// The update check and its setting, without controls when the app has no updater.
    let updates: UpdateController
    
    private let proxyEnvironment: ProxyEnvironment
    private var cancellables = Set<AnyCancellable>()
    
    /// `defaults` holds the settings, `environment` receives the proxy variables and `log` receives the
    /// diagnostics of the engines, the model controller and the proxy; the app passes the standard domain, the process environment and `DiagnosticLog.app`.
    /// `systemMajorVersion` is the macOS major version, which decides how the Accessibility permission is named.
    /// `updater` is the app's updater, nil when the bundle has no feed.
    init(defaults: UserDefaults, environment: any EnvironmentWriting, log: DiagnosticLog, systemMajorVersion: Int, updater: (any SoftwareUpdater)?) {
        self.log = log
        self.updates = UpdateController(updater: updater)
        let accessibilityPermissionName = AccessibilityPermissionName(majorVersion: systemMajorVersion)
        self.accessibilityPermissionName = accessibilityPermissionName
        self.preferences = Preferences(defaults: defaults)
        self.proxyEnvironment = ProxyEnvironment(environment: environment, console: log.console)
        
        let permissionsService = PermissionsService()
        let transcriptionEngine = EngineSwitch(
            engines: [.whisper: WhisperEngine(console: log.console, appendToLog: log.append), .parakeet: ParakeetEngine(appendToLog: log.append)],
            catalog: ModelOption.all
        )
        self.permissionsService = permissionsService
        self.audioService = AudioCaptureService(input: MicrophoneInput(), now: { .now })
        self.session = DictationSession()
        self.modelController = ModelController(
            engine: transcriptionEngine,
            preferences: preferences,
            dictation: session,
            catalog: ModelOption.all,
            report: log.report
        )
        let hotkeyManager = HotkeyManager(store: ShortcutStore(defaults: defaults))
        self.hotkeyManager = hotkeyManager
        self.permissionRecovery = PermissionRecovery(
            permissions: permissionsService,
            isModelMissing: { [modelController] in modelController.isIdleWithoutModel },
            loadModel: { [modelController] in Task { await modelController.loadSelected() } },
            isShortcutActive: { hotkeyManager.isMonitoring },
            startShortcut: { hotkeyManager.start() }
        )
        self.clipboard = ClipboardWriter(pasteboard: { NSPasteboard.general })
        self.coordinator = TranscriptionCoordinator(
            dictation: session,
            settings: DictationSettings(preferences: preferences),
            permissions: { (permissionsService.microphoneGranted, permissionsService.accessibilityGranted) },
            audioService: audioService,
            transcriptionEngine: transcriptionEngine,
            textInjectionService: TextInjectionService(clipboard: clipboard),
            audioMuteService: AudioMuteService(devices: CoreAudioOutputDevices()),
            destinationProbe: FocusedDestinationProbe(),
            accessibilityName: accessibilityPermissionName
        )
        
        preferences.proxyEdits
            .sink { [proxyEnvironment] proxy in proxyEnvironment.apply(proxy) }
            .store(in: &cancellables)
        proxyEnvironment.apply(preferences.proxy)
    }
}
