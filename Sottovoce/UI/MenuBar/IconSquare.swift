import SwiftUI

/// An SF Symbol in ink on the teal gradient square, leading the popover's rows.
struct IconSquare: View {
    let symbol: String

    var body: some View {
        RoundedRectangle(cornerRadius: PopoverMetrics.iconRadius, style: .continuous)
            .fill(LinearGradient.svIcon)
            .overlay {
                Image(systemName: symbol)
                    .font(.system(size: PopoverMetrics.iconSymbolSize, weight: .medium))
                    .foregroundStyle(Color.svIconInk)
            }
            .frame(width: PopoverMetrics.iconSize, height: PopoverMetrics.iconSize)
            .accessibilityHidden(true)
    }
}
