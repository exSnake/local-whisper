import AppKit
import SwiftUI
import Testing
@testable import Sottovoce

/// Renders every popover state and the glyph states to PNG files. Run with
/// `SOTTOVOCE_SNAPSHOTS=<directory> swift test --filter Snapshot`.
@MainActor
@Suite(.enabled(if: SnapshotRenderer.isEnabled))
struct PopoverSnapshotTests {
    nonisolated private static let text = "Move the design review to Thursday afternoon and send Giulia the draft before the call."

    /// One popover state per line: the file name and the status it shows.
    nonisolated static let cases: [(String, MenuBarStatus)] = [
        ("popover-idle", .fixture(lastTranscription: text)),
        ("popover-recording", .fixture(state: .recording, lastTranscription: text)),
        ("popover-transcribing", .fixture(state: .transcribing, lastTranscription: text)),
        ("popover-downloading", .fixture(isModelLoaded: false, loadPhase: .downloading(ModelOption.option(ModelOption.whisperTurboID), progress: 0.34))),
        ("popover-loading", .fixture(isModelLoaded: false, loadPhase: .loading(ModelOption.option(ModelOption.whisperTurboID)))),
        ("popover-microphone-missing", .fixture(isModelLoaded: false, microphoneGranted: false)),
        ("popover-accessibility-missing", .fixture(accessibilityGranted: false)),
        ("popover-accessibility-missing-macos27", .fixture(accessibilityGranted: false, accessibilityName: .deviceControlAndDataAccess)),
        ("popover-restart", .fixture(needsRelaunch: true)),
        ("popover-error", .fixture(state: .error("Could not insert the text in this app"), lastTranscription: text)),
        ("popover-parakeet", .fixture(model: ModelOption.option(ModelOption.parakeetUltraID), language: "it")),
        ("popover-kept-back-error", .fixture(state: .error(DeliveryFailure.clipboardChanged.localizedDescription), lastTranscription: text, deliveryFailure: .clipboardChanged)),
        ("popover-kept-back", .fixture(lastTranscription: text, deliveryFailure: .destinationChanged)),
        ("popover-model-pending", .fixture(state: .recording, lastTranscription: text, modelNotice: .pending(modelName: "Parakeet Ultra", afterDictation: true))),
        ("popover-load-failed", .fixture(model: ModelOption.option(ModelOption.parakeetUltraID), isModelLoaded: false, modelNotice: .failed(ModelLoadFailure(modelName: "Parakeet Ultra", fallbackName: "Whisper Large v3 Turbo")))),
    ]

    /// One update row state per line: the file name and the controls the updater offers.
    nonisolated static let updateCases: [(String, UpdateControls)] = [
        ("popover-updates", UpdateControls(canCheck: true, checksAutomatically: true)),
        ("popover-updates-checking", UpdateControls(canCheck: false, checksAutomatically: true)),
    ]

    @Test(arguments: cases.map(\.0))
    func popover(_ name: String) throws {
        let status = Self.cases.first { $0.0 == name }!.1
        try SnapshotRenderer.write(Self.content(status: status, updates: nil), name: name)
    }

    @Test(arguments: updateCases.map(\.0))
    func popoverWithUpdater(_ name: String) throws {
        let updates = Self.updateCases.first { $0.0 == name }!.1
        try SnapshotRenderer.write(Self.content(status: .fixture(lastTranscription: Self.text), updates: updates), name: name)
    }

    private static func content(status: MenuBarStatus, updates: UpdateControls?) -> PopoverContent {
        PopoverContent(
            status: status,
            keycaps: [.label("⌥"), .label("⌘")],
            indicator: recordingIndicator(),
            permissions: PermissionActions(permissions: PermissionsService(), openURL: { _ in }, promptForAccessibility: {}),
            updates: updates,
            copyToClipboard: { _ in .copied },
            checkForUpdates: {},
            openSettings: {},
            quit: {}
        )
    }

    @Test func glyph() throws {
        let tones: [(String, MenuBarStatus.Tone)] = [
            ("Ready", .ready), ("Loading model", .busy), ("Recording", .recording),
            ("Transcribing", .transcribing), ("Needs attention", .attention),
        ]
        let row = HStack(spacing: 24) {
            ForEach(tones, id: \.0) { label, tone in
                VStack(spacing: 6) {
                    GlyphPreview(appearance: GlyphAppearance(tone: tone))
                    Text(label).font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .padding(16)
        try SnapshotRenderer.write(row, name: "glyph")
    }

    private static func recordingIndicator() -> OverlayModel {
        let indicator = OverlayModel()
        indicator.recordingStartedAt = Date().addingTimeInterval(-7)
        for level in [0.2, 0.5, 0.8, 1, 0.6, 0.4, 0.7, 0.3] as [Float] {
            indicator.pushLevel(level)
        }
        return indicator
    }
}

/// The glyph as the status item button draws it, with the system dimming approximated by opacity.
private struct GlyphPreview: View {
    let appearance: GlyphAppearance

    var body: some View {
        Image(nsImage: MenuBarGlyph.templateImage())
            .renderingMode(.template)
            .foregroundStyle(appearance.tint.map { AnyShapeStyle(Color(nsColor: $0)) } ?? AnyShapeStyle(.primary))
            .opacity(appearance.dimmed ? 0.35 : 1)
    }
}
