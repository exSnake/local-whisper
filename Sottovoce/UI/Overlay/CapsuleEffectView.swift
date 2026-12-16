import AppKit

/// Visual effect view masked to a capsule. A mask image is used because a layer corner radius
/// does not clip behind-window blending.
final class CapsuleEffectView: NSVisualEffectView {
    private var maskRadius: CGFloat = -1
    
    override func layout() {
        super.layout()
        let radius = (min(bounds.width, bounds.height) / 2).rounded()
        guard radius != maskRadius else { return }
        maskRadius = radius
        maskImage = Self.capsuleMask(radius: radius)
    }
    
    private static func capsuleMask(radius: CGFloat) -> NSImage {
        let side = radius * 2 + 1
        let image = NSImage(size: NSSize(width: side, height: side), flipped: false) { rect in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
        image.resizingMode = .stretch
        return image
    }
}
