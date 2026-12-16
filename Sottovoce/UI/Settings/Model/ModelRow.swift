import SwiftUI

/// One model in the list: name, description, its load state and size. Choosing it saves it and loads it.
struct ModelRow: View {
    let row: ModelListState.Row
    let select: () -> Void

    var body: some View {
        Button(action: select) {
            HStack(spacing: 8) {
                Image(systemName: "checkmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color.svAccent)
                    .opacity(row.isSelected ? 1 : 0)
                    .frame(width: 14)
                VStack(alignment: .leading, spacing: 1) {
                    Text(row.name)
                        .fontWeight(row.isSelected ? .semibold : .regular)
                    Text(row.description)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 12)
                ModelRowStatus(status: row.status)
                Text(row.size)
                    .font(.callout)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 52, alignment: .trailing)
            }
            .frame(minHeight: SettingsMetrics.modelRowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(row.name)
        .accessibilityValue([row.description, accessibilityStatus, row.size].compactMap { $0 }.joined(separator: ", "))
        .accessibilityAddTraits(row.isSelected ? [.isButton, .isSelected] : .isButton)
    }

    private var accessibilityStatus: String? {
        switch row.status {
        case .none: return nil
        case .loaded: return "Loaded"
        case .loading: return "Loading"
        case .downloading(let percent): return "Downloading, \(percent) percent"
        case .pending: return "Loads next"
        }
    }
}
