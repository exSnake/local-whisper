import SwiftUI

/// The list of panes. The arrow keys move the selection while the sidebar has focus.
struct SettingsSidebar: View {
    @Binding var selection: SettingsPane

    var body: some View {
        VStack(spacing: SettingsMetrics.sidebarRowSpacing) {
            ForEach(SettingsPane.allCases) { pane in
                SidebarRow(pane: pane, isSelected: pane == selection) { selection = pane }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, SettingsMetrics.sidebarPadding)
        .padding(.top, SettingsMetrics.sidebarPadding)
        .focusable()
        .focusEffectDisabled()
        .onMoveCommand { direction in
            switch direction {
            case .up: selection = selection.previous
            case .down: selection = selection.next
            default: break
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Settings")
    }
}
