import SwiftUI

/// Three dots that pulse in turn while transcribing; steady when motion is reduced.
struct ActivityDots: View {
    let vertical: Bool
    let animated: Bool
    
    private static let period = 1.1
    private static let stagger = 0.18
    
    var body: some View {
        TimelineView(.animation(paused: !animated)) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            let layout = vertical ? AnyLayout(VStackLayout(spacing: 4)) : AnyLayout(HStackLayout(spacing: 4))
            layout {
                ForEach(0..<3, id: \.self) { index in
                    let pulse = animated ? Self.pulse(at: time - Double(index) * Self.stagger) : 0.73
                    Circle()
                        .frame(width: 5, height: 5)
                        .opacity(0.25 + 0.75 * pulse)
                        .scaleEffect(animated ? 0.8 + 0.3 * pulse : 1)
                }
            }
        }
    }
    
    /// Rises quickly to full strength, then fades back over the rest of the period
    private static func pulse(at time: TimeInterval) -> Double {
        let phase = (time / period).truncatingRemainder(dividingBy: 1)
        let wrapped = phase < 0 ? phase + 1 : phase
        return wrapped < 0.4 ? wrapped / 0.4 : (1 - wrapped) / 0.6
    }
}
