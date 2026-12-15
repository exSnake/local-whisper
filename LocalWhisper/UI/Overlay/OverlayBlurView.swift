import AppKit
import SwiftUI

/// Dark behind-window blur shaped as a capsule that follows the view's size.
/// It stays active although its window is never key.
struct OverlayBlurView: NSViewRepresentable {
    func makeNSView(context: Context) -> CapsuleEffectView {
        let view = CapsuleEffectView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        view.appearance = NSAppearance(named: .darkAqua)
        return view
    }
    
    func updateNSView(_ nsView: CapsuleEffectView, context: Context) {}
}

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
