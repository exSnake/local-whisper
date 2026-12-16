import Foundation

extension OverlayController {
    struct DragSession {
        let mouseStart: CGPoint
        let originStart: CGPoint
        var isDragging = false
    }
}
