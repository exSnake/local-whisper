import SwiftUI

/// The popover's layout for a given status. It holds no state of the app, so previews and the
/// snapshot tests render it from a plain `MenuBarStatus`.
struct PopoverContent: View {
    let status: MenuBarStatus
    let keycaps: [Keycap]
    /// The indicator model, whose levels, start time and cancel command the dictation strip shows.
    let indicator: OverlayModel
    let permissions: PermissionActions
    let copyToClipboard: (String) -> CopyFeedback
    let openSettings: () -> Void
    let quit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: PopoverMetrics.blockSpacing) {
            PopoverHeader(status: status, keycaps: keycaps)
            StateBlock(block: status.block, notice: status.sessionNotice, indicator: indicator)
            ModelStatusRow(row: status.model)
            if status.showsPermissions {
                PermissionsBlock(
                    microphoneGranted: status.microphoneGranted,
                    accessibilityGranted: status.accessibilityGranted,
                    accessibilityTitle: status.accessibilityTitle,
                    needsRelaunch: status.needsRelaunch,
                    permissions: permissions
                )
            }
            if let text = status.lastTranscription {
                LastTranscriptionCard(text: text, copy: copyToClipboard)
            }
            VStack(spacing: 0) {
                Divider().padding(.bottom, 4)
                PopoverMenuRow(title: "Settings…", keyEquivalent: ",", action: openSettings)
                PopoverMenuRow(title: "Quit Sottovoce", keyEquivalent: "q", action: quit)
            }
            .padding(.horizontal, -6)
        }
        .padding(PopoverMetrics.padding)
        .frame(width: PopoverMetrics.width)
        .fixedSize(horizontal: false, vertical: true)
        .tint(Color.svAccent)
    }
}
