import AppKit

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

/// Where the on-screen indicator sits: a screen edge, a position along it and the display it belongs to.
struct OverlayPlacement: Equatable {
    var edge: OverlayEdge
    /// Center of the indicator along the edge, from 0 (left or bottom end) to 1 (right or top end).
    var fraction: CGFloat
    /// Stable identifier of the display; nil means the primary display.
    var screenID: String?
    
    /// Bottom center of the primary display.
    static let standard = OverlayPlacement(edge: .bottom, fraction: 0.5, screenID: nil)
    
    private enum Key {
        static let edge = "overlayEdge"
        static let fraction = "overlayPosition"
        static let screen = "overlayScreen"
    }
    
    /// The placement saved in `defaults`, or `standard` when none was saved.
    static func load(from defaults: UserDefaults = .standard) -> OverlayPlacement {
        guard let rawEdge = defaults.string(forKey: Key.edge),
              let edge = OverlayEdge(rawValue: rawEdge) else {
            return .standard
        }
        let fraction = defaults.object(forKey: Key.fraction) as? Double ?? 0.5
        return OverlayPlacement(
            edge: edge,
            fraction: min(max(CGFloat(fraction), 0), 1),
            screenID: defaults.string(forKey: Key.screen)
        )
    }
    
    /// Persist the placement so it is restored at the next launch.
    func save(to defaults: UserDefaults = .standard) {
        defaults.set(edge.rawValue, forKey: Key.edge)
        defaults.set(Double(fraction), forKey: Key.fraction)
        defaults.set(screenID, forKey: Key.screen)
    }
    
    /// The display this placement refers to, or the primary display when that one is not connected.
    var screen: NSScreen? {
        if let screenID, let match = NSScreen.screens.first(where: { $0.stableID == screenID }) {
            return match
        }
        return NSScreen.screens.first ?? NSScreen.main
    }
    
    /// Frame of a pill of `size` on `screen`, kept inside the visible frame so it avoids the Dock and menu bar.
    func pillFrame(size: CGSize, on screen: NSScreen) -> CGRect {
        pillFrame(size: size, in: screen.visibleFrame)
    }
    
    /// Frame of a pill of `size` kept inside `area`, a screen's visible frame.
    func pillFrame(size: CGSize, in area: CGRect) -> CGRect {
        let inset = OverlayMetrics.edgeInset
        
        switch edge {
        case .bottom:
            let centerX = Self.clamp(
                area.minX + fraction * area.width,
                lower: area.minX + inset + size.width / 2,
                upper: area.maxX - inset - size.width / 2
            )
            return CGRect(x: centerX - size.width / 2, y: area.minY + inset, width: size.width, height: size.height)
        case .left, .right:
            let centerY = Self.clamp(
                area.minY + fraction * area.height,
                lower: area.minY + inset + size.height / 2,
                upper: area.maxY - inset - size.height / 2
            )
            let x = edge == .left ? area.minX + inset : area.maxX - inset - size.width
            return CGRect(x: x, y: centerY - size.height / 2, width: size.width, height: size.height)
        }
    }
    
    /// The placement on the edge closest to `pillCenter`, on the display under it or the nearest one.
    static func nearest(to pillCenter: CGPoint) -> OverlayPlacement {
        let screens = NSScreen.screens
        let screen = screens.first(where: { $0.frame.contains(pillCenter) })
            ?? screens.min(by: { distance(from: pillCenter, to: $0.frame) < distance(from: pillCenter, to: $1.frame) })
        guard let screen else { return .standard }
        return nearest(to: pillCenter, in: screen.visibleFrame, screenID: screen.stableID)
    }
    
    /// The placement on the edge of `area`, a screen's visible frame, closest to `pillCenter`.
    static func nearest(to pillCenter: CGPoint, in area: CGRect, screenID: String?) -> OverlayPlacement {
        let distances: [(edge: OverlayEdge, distance: CGFloat)] = [
            (.left, abs(pillCenter.x - area.minX)),
            (.bottom, abs(pillCenter.y - area.minY)),
            (.right, abs(area.maxX - pillCenter.x)),
        ]
        let edge = distances.min(by: { $0.distance < $1.distance })?.edge ?? .bottom
        
        let fraction: CGFloat
        if edge == .bottom {
            fraction = area.width > 0 ? (pillCenter.x - area.minX) / area.width : 0.5
        } else {
            fraction = area.height > 0 ? (pillCenter.y - area.minY) / area.height : 0.5
        }
        
        return OverlayPlacement(edge: edge, fraction: clamp(fraction, lower: 0, upper: 1), screenID: screenID)
    }
    
    private static func clamp(_ value: CGFloat, lower: CGFloat, upper: CGFloat) -> CGFloat {
        guard lower <= upper else { return (lower + upper) / 2 }
        return min(max(value, lower), upper)
    }
    
    private static func distance(from point: CGPoint, to rect: CGRect) -> CGFloat {
        let dx = max(rect.minX - point.x, 0, point.x - rect.maxX)
        let dy = max(rect.minY - point.y, 0, point.y - rect.maxY)
        return hypot(dx, dy)
    }
}

extension NSScreen {
    /// Identifier of the display that stays the same across reconnects and restarts.
    var stableID: String? {
        guard let number = deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber,
              let uuid = CGDisplayCreateUUIDFromDisplayID(number.uint32Value)?.takeRetainedValue() else {
            return nil
        }
        return CFUUIDCreateString(nil, uuid) as String?
    }
}
