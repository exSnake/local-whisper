import SwiftUI

/// One keycap of the shortcut.
struct KeycapLabel: View {
    let keycap: Keycap

    var body: some View {
        content
            .font(.system(size: PopoverMetrics.keycapFontSize, weight: .medium))
            .padding(.horizontal, PopoverMetrics.keycapPadding)
            .frame(minWidth: PopoverMetrics.keycapMinWidth, minHeight: PopoverMetrics.keycapHeight, maxHeight: PopoverMetrics.keycapHeight)
            .background(
                RoundedRectangle(cornerRadius: PopoverMetrics.keycapRadius, style: .continuous)
                    .fill(.quaternary.opacity(0.7))
            )
            .overlay(
                RoundedRectangle(cornerRadius: PopoverMetrics.keycapRadius, style: .continuous)
                    .strokeBorder(Color(nsColor: .separatorColor), lineWidth: 0.5)
            )
    }

    @ViewBuilder
    private var content: some View {
        switch keycap {
        case .globe: Image(systemName: "globe")
        case .label(let text): Text(text)
        }
    }
}
