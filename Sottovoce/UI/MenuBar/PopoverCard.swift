import SwiftUI

/// The rounded, lightly filled box that groups a row of the popover.
struct PopoverCard: ViewModifier {
    let padded: Bool

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: PopoverMetrics.cardRadius, style: .continuous)
        content
            .padding(.vertical, padded ? PopoverMetrics.cardVerticalPadding : 0)
            .padding(.horizontal, PopoverMetrics.cardHorizontalPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(shape.fill(.quaternary.opacity(PopoverMetrics.cardFillOpacity)))
            .overlay(shape.strokeBorder(Color(nsColor: .separatorColor), lineWidth: PopoverMetrics.cardStroke))
    }
}

extension View {
    /// Wraps the view in a popover card; `padded` false leaves the vertical padding to the rows inside.
    func popoverCard(padded: Bool = true) -> some View {
        modifier(PopoverCard(padded: padded))
    }
}
