import SwiftUI

/// The model in use with its language, its download progress or why none is loaded, and the model
/// controller's short message.
struct ModelStatusRow: View {
    let row: MenuBarStatus.ModelRow

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 9) {
                IconSquare(symbol: "waveform")
                VStack(alignment: .leading, spacing: 2) {
                    Text(row.title)
                        .font(.system(size: PopoverMetrics.titleSize))
                        .lineLimit(1)
                    if case .progress(let fraction) = row.mark {
                        ProgressView(value: fraction)
                            .progressViewStyle(.linear)
                            .controlSize(.small)
                            .accessibilityLabel("Download")
                    }
                    if let detail = row.detail {
                        Text(detail)
                            .font(.system(size: PopoverMetrics.statusSize))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
                if row.mark == .loaded {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Color.svAccent)
                        .accessibilityLabel("Loaded")
                }
            }
            if let notice = row.notice {
                StatusNotice(text: notice)
            }
        }
        .popoverCard()
    }
}
