import AppKit

/// The Sottovoce glyph drawn in code, so the menu bar icon needs no resource bundle in the packaged app.
enum MenuBarGlyph {
    /// Returns the glyph as a template image, so macOS tints it for light and dark menu bars.
    static func templateImage(height: CGFloat = 18) -> NSImage {
        let size = NSSize(width: height, height: height)
        let image = NSImage(size: size, flipped: true) { rect in
            // The path lives in a 10...90 square, the same viewBox as docs/brand/glyph-a.svg.
            let scale = rect.height / 80
            let transform = NSAffineTransform()
            transform.scale(by: scale)
            transform.translateX(by: -10, yBy: -10)
            let path = glyphPath()
            path.transform(using: transform as AffineTransform)
            NSColor.black.setFill()
            path.fill()
            return true
        }
        image.isTemplate = true
        return image
    }

    private static func glyphPath() -> NSBezierPath {
        let path = NSBezierPath()
        func point(_ x: CGFloat, _ y: CGFloat) -> NSPoint { NSPoint(x: x, y: y) }
        func curve(_ c1x: CGFloat, _ c1y: CGFloat, _ c2x: CGFloat, _ c2y: CGFloat, _ x: CGFloat, _ y: CGFloat) {
            path.curve(to: point(x, y), controlPoint1: point(c1x, c1y), controlPoint2: point(c2x, c2y))
        }
        path.move(to: point(80, 24))
        curve(66, 27, 54, 14, 35, 23)
        curve(17, 32, 21, 51, 40, 56)
        path.line(to: point(54, 60))
        curve(61, 62, 60, 68, 51, 69)
        curve(42, 70, 32, 65, 20, 73)
        curve(36, 75, 46, 86, 65, 77)
        curve(83, 68, 79, 49, 60, 44)
        path.line(to: point(46, 40))
        curve(39, 38, 40, 32, 49, 31)
        curve(58, 30, 68, 35, 80, 24)
        path.close()
        return path
    }
}
