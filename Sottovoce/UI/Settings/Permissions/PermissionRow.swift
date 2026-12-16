import SwiftUI

/// One permission in Settings: what it is for, and either that it is allowed or a way to allow it.
struct PermissionRow: View {
    let symbol: String
    let title: String
    let detail: String
    let isGranted: Bool
    let openSettings: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            IconSquare(symbol: symbol, size: .permission)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 12)
            if isGranted {
                Label("Allowed", systemImage: "checkmark.circle.fill")
                    .font(.callout)
                    .foregroundStyle(Color.svAccent)
            } else {
                Button("Open Settings", action: openSettings)
                    .buttonStyle(.accent)
                    .accessibilityLabel("Open Settings for \(title)")
            }
        }
        .padding(.vertical, 3)
        .accessibilityElement(children: .contain)
    }
}
