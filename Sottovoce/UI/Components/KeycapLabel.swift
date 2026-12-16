import SwiftUI

/// One keycap of the shortcut.
struct KeycapLabel: View {
    let keycap: Keycap

    var body: some View {
        content
            .font(.system(size: KeycapMetrics.fontSize, weight: .medium))
            .padding(.horizontal, KeycapMetrics.padding)
            .frame(minWidth: KeycapMetrics.minWidth, minHeight: KeycapMetrics.height, maxHeight: KeycapMetrics.height)
            .background(
                RoundedRectangle(cornerRadius: KeycapMetrics.radius, style: .continuous)
                    .fill(.quaternary.opacity(0.7))
            )
            .overlay(
                RoundedRectangle(cornerRadius: KeycapMetrics.radius, style: .continuous)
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
