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
