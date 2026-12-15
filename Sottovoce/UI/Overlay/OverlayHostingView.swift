import AppKit
import SwiftUI

/// Hosts the indicator's SwiftUI content. It accepts the first click and reports pointer hover
/// even though its window is never key.
final class OverlayHostingView<Content: View>: NSHostingView<Content> {
    /// Called with `true` when the pointer enters the view and `false` when it leaves.
    var onHoverChange: ((Bool) -> Void)?
    private var hoverArea: NSTrackingArea?
    
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }
    
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hoverArea {
            removeTrackingArea(hoverArea)
        }
        let area = NSTrackingArea(
            rect: .zero,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        hoverArea = area
    }
    
    override func mouseEntered(with event: NSEvent) {
        super.mouseEntered(with: event)
        if event.trackingArea === hoverArea {
            onHoverChange?(true)
        }
    }
    
    override func mouseExited(with event: NSEvent) {
        super.mouseExited(with: event)
        if event.trackingArea === hoverArea {
            onHoverChange?(false)
        }
    }
}
