import AppKit

/// Sizes and timings of the on-screen indicator, shared by its view and the window that hosts it.
enum OverlayMetrics {
    /// Transparent margin around the pill that holds its shadow and widens the hover target.
    static let shadowPadding: CGFloat = 10
    /// Distance between the pill and the edge of the screen's visible frame, wider than the shadow so the window stays on one display.
    static let edgeInset: CGFloat = shadowPadding + 2
    /// Pointer travel that turns a press into a drag.
    static let dragThreshold: CGFloat = 4
    static let transitionDuration: TimeInterval = 0.18
    static let fontSize: CGFloat = 12
    static var errorDisplayFont: NSFont { .systemFont(ofSize: fontSize, weight: .medium) }
    
    static let idleOpacity: Double = 0.85
    /// Opacity of the capsule tint over its blur.
    static let tintOpacity: Double = 0.6
    static let contentPadding: CGFloat = 12
    static let closeButtonSize: CGFloat = 18
    static let barCount = 8
    
    private static let idleLength: CGFloat = 44
    private static let idleThickness: CGFloat = 12
    private static let hoverLength: CGFloat = 96
    private static let hoverThickness: CGFloat = 28
    private static let activeThickness: CGFloat = 32
    private static let recordingLength: CGFloat = 156
    private static let recordingVerticalLength: CGFloat = 128
    private static let transcribingLength: CGFloat = 172
    private static let transcribingVerticalLength: CGFloat = 84
    private static let errorMinLength: CGFloat = 120
    private static let errorMaxLength: CGFloat = 280
    private static let errorMaxVerticalLength: CGFloat = 220
    private static let glyphSize: CGFloat = 14
    private static let itemSpacing: CGFloat = 8
    
    /// Size of the pill for an edge, a dictation state and the hover state.
    static func pillSize(edge: OverlayEdge, state: TranscriptionState, isHovering: Bool) -> CGSize {
        let length: CGFloat
        let thickness: CGFloat
        
        switch state {
        case .idle where isHovering:
            thickness = edge.isVertical ? activeThickness : hoverThickness
            length = edge.isVertical ? activeThickness : hoverLength
        case .idle:
            thickness = idleThickness
            length = idleLength
        case .recording:
            thickness = activeThickness
            length = edge.isVertical ? recordingVerticalLength : recordingLength
        case .transcribing:
            thickness = activeThickness
            length = edge.isVertical ? transcribingVerticalLength : transcribingLength
        case .error(let message):
            thickness = activeThickness
            length = errorLength(for: message, vertical: edge.isVertical)
        }
        
        return edge.isVertical
            ? CGSize(width: thickness, height: length)
            : CGSize(width: length, height: thickness)
    }
    
    /// Room left for the error message once the glyph and padding are accounted for.
    static func errorTextLength(forPillLength length: CGFloat) -> CGFloat {
        max(length - contentPadding * 2 - glyphSize - itemSpacing, 0)
    }
    
    private static func errorLength(for message: String, vertical: Bool) -> CGFloat {
        let textWidth = ceil((message as NSString).size(withAttributes: [.font: errorDisplayFont]).width)
        let fitted = textWidth + contentPadding * 2 + glyphSize + itemSpacing
        return min(max(fitted, errorMinLength), vertical ? errorMaxVerticalLength : errorMaxLength)
    }
}
