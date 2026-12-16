import AppKit
import Carbon.HIToolbox
import SwiftUI
import Testing
@testable import Sottovoce

/// Renders every Settings pane and state at the default window size. Run with
/// `SOTTOVOCE_SNAPSHOTS=<directory> swift test --filter Snapshot`.
@MainActor
@Suite(.enabled(if: SnapshotRenderer.isEnabled))
struct SettingsSnapshotTests {
    private static let turbo = ModelOption.option(ModelOption.whisperTurboID)
    private static let parakeet = ModelOption.option(ModelOption.parakeetUltraID)
    private static let large = ModelOption.option("openai_whisper-large-v3-v20240930_626MB")
    private static let formatter = ShortcutFormatter(keyName: { _ in nil })

    /// One Settings state per line: the file name, the pane, and the pane's content.
    nonisolated static let cases: [(String, SettingsPane, @MainActor @Sendable () -> AnyView)] = [
        ("settings-dictation", .dictation, { dictation(.default) }),
        ("settings-dictation-globe", .dictation, { dictation(Shortcut(keyCode: UInt16(kVK_Function), modifiers: [])) }),
        ("settings-dictation-key", .dictation, { dictation(Shortcut(keyCode: UInt16(kVK_Space), modifiers: [.maskControl, .maskShift])) }),
        ("settings-dictation-function-key", .dictation, { dictation(Shortcut(keyCode: UInt16(kVK_F5), modifiers: [])) }),
        ("settings-dictation-capturing", .dictation, { dictation(.default, isCapturing: true) }),
        ("settings-model-whisper", .model, { model(selected: turbo, loaded: turbo) }),
        ("settings-model-parakeet", .model, { model(selected: parakeet, loaded: parakeet, language: "it") }),
        ("settings-model-downloading", .model, { model(selected: large, loaded: nil, phase: .downloading(large, progress: 0.34)) }),
        ("settings-model-loading", .model, { model(selected: large, loaded: nil, phase: .loading(large)) }),
        ("settings-model-fallback", .model, { model(selected: large, loaded: turbo) }),
        ("settings-model-pending", .model, { model(selected: parakeet, loaded: turbo, pending: parakeet, notice: .pending(modelName: parakeet.name, afterDictation: true)) }),
        ("settings-model-load-failed", .model, { model(selected: large, loaded: nil, notice: .failed(ModelLoadFailure(modelName: large.name, fallbackName: turbo.name))) }),
        ("settings-model-none", .model, { model(selected: turbo, loaded: nil) }),
        ("settings-vocabulary-empty", .vocabulary, { vocabulary([]) }),
        ("settings-vocabulary", .vocabulary, { vocabulary(["Sottovoce", "WhisperKit", "Giulia Esposito", "xhub", "Grafana", "Kubernetes", "PostgreSQL"]) }),
        ("settings-permissions", .permissions, { permissions(microphone: true, accessibility: true) }),
        ("settings-permissions-microphone-missing", .permissions, { permissions(microphone: false, accessibility: true) }),
        ("settings-permissions-accessibility-missing", .permissions, { permissions(microphone: true, accessibility: false) }),
        ("settings-permissions-accessibility-missing-macos27", .permissions, { permissions(microphone: true, accessibility: false, name: .deviceControlAndDataAccess) }),
        ("settings-permissions-restart", .permissions, { permissions(microphone: true, accessibility: true, needsRelaunch: true) }),
        ("settings-about", .about, { about(updates: nil) }),
        ("settings-about-updates", .about, { about(updates: UpdateControls(canCheck: true, checksAutomatically: true)) }),
        ("settings-about-updates-checking", .about, { about(updates: UpdateControls(canCheck: false, checksAutomatically: false)) }),
    ]

    @Test(arguments: cases.map(\.0))
    func settings(_ name: String) throws {
        let (_, pane, content) = Self.cases.first { $0.0 == name }!
        try SnapshotRenderer.write(
            SettingsLayout(selection: .constant(pane), detail: content())
                .frame(width: SettingsMetrics.windowWidth, height: SettingsMetrics.windowHeight)
                .environment(\.controlActiveState, .key),
            name: name
        )
    }

    private static func dictation(_ shortcut: Shortcut, isCapturing: Bool = false) -> AnyView {
        AnyView(DictationPane(
            state: DictationPaneState(shortcut: shortcut, keycaps: formatter.keycaps(of: shortcut), isCapturing: isCapturing),
            isCapturing: .constant(isCapturing),
            muteSpeakers: .constant(true),
            showIndicator: .constant(true),
            typeEachCharacter: .constant(false),
            captureField: EmptyView(),
            applyPreset: { _ in },
            openKeyboardSettings: {}
        ))
    }

    private static func model(
        selected: ModelOption,
        loaded: ModelOption?,
        phase: ModelLoadPhase = .idle,
        language: String = "en",
        pending: ModelOption? = nil,
        notice: ModelNotice? = nil
    ) -> AnyView {
        AnyView(ModelPane(
            state: ModelListState(
                catalog: ModelOption.all,
                selectedID: selected.id,
                loadedID: loaded?.id,
                isModelLoaded: loaded != nil,
                loadPhase: phase,
                pendingID: pending?.id,
                current: loaded ?? selected,
                notice: notice
            ),
            language: .constant(language),
            select: { _ in }
        ))
    }

    private static func vocabulary(_ terms: [String]) -> AnyView {
        AnyView(VocabularyPane(terms: terms, newWord: .constant(""), add: {}, remove: { _ in }))
    }

    private static func permissions(
        microphone: Bool,
        accessibility: Bool,
        needsRelaunch: Bool = false,
        name: AccessibilityPermissionName = .accessibility
    ) -> AnyView {
        AnyView(PermissionsPane(
            microphoneGranted: microphone,
            accessibilityGranted: accessibility,
            accessibilityTitle: name.title,
            needsRelaunch: needsRelaunch,
            actions: PermissionActions(permissions: PermissionsService(), openURL: { _ in }, promptForAccessibility: {})
        ))
    }

    private static func about(updates: UpdateControls?) -> AnyView {
        AnyView(AboutPane(
            logo: logo,
            version: AppVersion(info: ["CFBundleShortVersionString": "0.4.0", "CFBundleVersion": "12"]),
            updates: updates,
            checksAutomatically: .constant(updates?.checksAutomatically ?? false),
            checkForUpdates: {}
        ))
    }

    private static var logo: NSImage? {
        let icon = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sottovoce/Resources/AppIcon.icns")
        return NSImage(contentsOf: icon)
    }
}
