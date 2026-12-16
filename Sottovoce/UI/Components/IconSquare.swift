import SwiftUI

/// An SF Symbol in ink on the teal gradient square, leading rows in the popover and in Settings.
struct IconSquare: View {
    /// The side, corner radius and symbol size of a square.
    struct Size {
        let side: CGFloat
        let radius: CGFloat
        let symbol: CGFloat

        /// Rows of the popover.
        static let popover = Size(side: 24, radius: 6, symbol: 14)
        /// The Settings sidebar.
        static let sidebar = Size(side: 20, radius: 5, symbol: 12)
        /// Permission rows in Settings.
        static let permission = Size(side: 28, radius: 7, symbol: 15)
    }

    let symbol: String
    var size: Size = .popover

    var body: some View {
        RoundedRectangle(cornerRadius: size.radius, style: .continuous)
            .fill(LinearGradient.svIcon)
            .overlay {
                Image(systemName: symbol)
                    .font(.system(size: size.symbol, weight: .medium))
                    .foregroundStyle(Color.svIconInk)
            }
            .frame(width: size.side, height: size.side)
            .accessibilityHidden(true)
    }
}
