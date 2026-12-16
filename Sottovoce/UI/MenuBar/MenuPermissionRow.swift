import SwiftUI

/// One permission in the popover: what it is for, and a way to allow it while it is off.
struct MenuPermissionRow: View {
    let symbol: String
    let title: String
    let detail: String
    let granted: Bool
    let action: () -> Void

    var body: some View {
        HStack(spacing: 9) {
            IconSquare(symbol: symbol)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: PopoverMetrics.titleSize))
                Text(detail)
                    .font(.system(size: PopoverMetrics.statusSize))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 4)
            if granted {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(Color.svAccent)
                    .accessibilityLabel("Allowed")
            } else {
                Button("Open Settings", action: action)
                    .controlSize(.small)
                    .accessibilityLabel("Open Settings for \(title)")
            }
        }
        .padding(.vertical, 7)
    }
}
