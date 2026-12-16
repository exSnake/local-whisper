import CoreGraphics

/// Sizes of the menu bar popover and its parts.
enum PopoverMetrics {
    static let width: CGFloat = 300
    static let padding: CGFloat = 12
    static let blockSpacing: CGFloat = 10

    static let logoSize: CGFloat = 30
    static let headerSpacing: CGFloat = 10
    static let titleSize: CGFloat = 13
    static let statusSize: CGFloat = 11
    static let statusDotSize: CGFloat = 6

    static let keycapHeight: CGFloat = 19
    static let keycapMinWidth: CGFloat = 20
    static let keycapPadding: CGFloat = 5
    static let keycapRadius: CGFloat = 5
    static let keycapFontSize: CGFloat = 11
    static let keycapGap: CGFloat = 3

    static let stripHeight: CGFloat = 32
    static let stripLeadingPadding: CGFloat = 12
    static let stripTrailingPadding: CGFloat = 7
    static let stripSpacing: CGFloat = 8
    /// Opacity of the strip tint over its blur.
    static let stripTintOpacity: Double = 0.82

    static let cardRadius: CGFloat = 8
    static let cardVerticalPadding: CGFloat = 8
    static let cardHorizontalPadding: CGFloat = 9
    static let cardFillOpacity: Double = 0.45
    static let cardStroke: CGFloat = 0.5

    static let iconSize: CGFloat = 24
    static let iconRadius: CGFloat = 6
    static let iconSymbolSize: CGFloat = 14

    static let menuRowHeight: CGFloat = 24
    static let menuRowPadding: CGFloat = 10
    static let menuRowRadius: CGFloat = 6

    /// How long the copy button shows its confirmation, in seconds.
    static let copiedDuration: Double = 2
}
