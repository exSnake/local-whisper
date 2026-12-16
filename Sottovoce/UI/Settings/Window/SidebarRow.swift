import SwiftUI

/// One pane in the Settings sidebar: its icon square and title, filled with the accent while selected.
struct SidebarRow: View {
    let pane: SettingsPane
    let isSelected: Bool
    let select: () -> Void

    var body: some View {
        Button(action: select) {
            HStack(spacing: 8) {
                IconSquare(symbol: pane.symbol, size: .sidebar)
                Text(pane.title)
                    .font(.system(size: 13))
                    .foregroundStyle(isSelected ? Color.svOnAccent : Color.primary)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 6)
            .frame(height: SettingsMetrics.sidebarRowHeight)
            .background(
                RoundedRectangle(cornerRadius: SettingsMetrics.sidebarRowRadius, style: .continuous)
                    .fill(isSelected ? Color.svAccent : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(pane.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
