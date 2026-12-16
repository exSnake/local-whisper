import SwiftUI

/// Logo, product name, status line and shortcut at the top of the popover.
struct PopoverHeader: View {
    let status: MenuBarStatus
    let keycaps: [Keycap]

    var body: some View {
        HStack(spacing: PopoverMetrics.headerSpacing) {
            AppLogo(size: PopoverMetrics.logoSize)
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("Sottovoce")
                        .font(.system(size: PopoverMetrics.titleSize, weight: .semibold))
                    Spacer(minLength: 4)
                    ShortcutKeys(keycaps: keycaps)
                }
                HStack(spacing: 5) {
                    StatusDot(tone: status.tone)
                    Text(status.statusLine)
                        .font(.system(size: PopoverMetrics.statusSize))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Status")
                .accessibilityValue(status.statusLine)
            }
        }
    }
}
