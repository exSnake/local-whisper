import Foundation

/// Screen edge the on-screen indicator docks to.
enum OverlayEdge: String, CaseIterable {
    case left
    case bottom
    case right
    
    /// Whether the indicator is a vertical capsule on this edge.
    var isVertical: Bool {
        self != .bottom
    }
}
