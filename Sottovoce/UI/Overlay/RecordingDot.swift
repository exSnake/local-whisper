import SwiftUI

/// Red recording dot that pulses unless motion is reduced.
struct RecordingDot: View {
    let animated: Bool
    
    var body: some View {
        let dot = Circle()
            .fill(Color(red: 1, green: 0.271, blue: 0.227))
            .frame(width: 8, height: 8)
        if animated {
            dot.phaseAnimator([1.0, 0.45]) { view, opacity in
                view.opacity(opacity)
            } animation: { _ in
                .easeInOut(duration: 0.7)
            }
        } else {
            dot
        }
    }
}
