import Combine

/// Starts what launch had to skip once the missing permission is granted: the model load after
/// Microphone, the shortcut after Accessibility. Each runs once per change from missing to granted.
@MainActor
final class PermissionRecovery: ObservableObject {
    /// Whether Accessibility is granted while the shortcut failed to start, which a relaunch fixes.
    @Published private(set) var needsRelaunch = false

    private let permissions: PermissionsService
    private let isModelMissing: () -> Bool
    private let loadModel: () -> Void
    private let isShortcutActive: () -> Bool
    private let startShortcut: () -> Bool
    private var cancellables = Set<AnyCancellable>()

    /// `isModelMissing` tells whether no model is in memory and none is loading, and `loadModel` starts
    /// loading the selected one. `isShortcutActive` tells whether the hotkey is heard, and `startShortcut`
    /// tries to start it and returns whether it is heard afterwards.
    init(
        permissions: PermissionsService,
        isModelMissing: @escaping () -> Bool,
        loadModel: @escaping () -> Void,
        isShortcutActive: @escaping () -> Bool,
        startShortcut: @escaping () -> Bool
    ) {
        self.permissions = permissions
        self.isModelMissing = isModelMissing
        self.loadModel = loadModel
        self.isShortcutActive = isShortcutActive
        self.startShortcut = startShortcut
    }

    /// Starts the shortcut when Accessibility is granted, then follows both permissions from their
    /// current values. Call once, after the launch check of the permissions.
    func begin() {
        if permissions.accessibilityGranted {
            tryShortcut()
        }
        permissions.$microphoneGranted
            .removeDuplicates()
            .dropFirst()
            .sink { [weak self] granted in
                if granted { self?.microphoneWasGranted() }
            }
            .store(in: &cancellables)
        permissions.$accessibilityGranted
            .removeDuplicates()
            .dropFirst()
            .sink { [weak self] granted in
                guard let self else { return }
                if granted {
                    tryShortcut()
                } else {
                    needsRelaunch = false
                }
            }
            .store(in: &cancellables)
    }

    private func microphoneWasGranted() {
        if isModelMissing() {
            loadModel()
        }
    }

    private func tryShortcut() {
        needsRelaunch = !isShortcutActive() && !startShortcut()
    }
}
