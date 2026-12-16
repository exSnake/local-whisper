import SwiftUI

/// Microphone level history drawn as bars; a fixed profile when motion is reduced.
struct LevelBars: View {
    let levels: [Float]
    let vertical: Bool
    let animated: Bool
    
    private static let restingProfile: [Float] = [0.3, 0.55, 0.8, 1, 0.7, 0.5, 0.35, 0.6]
    
    var body: some View {
        let values = animated ? levels : Self.restingProfile
        let layout = vertical ? AnyLayout(VStackLayout(spacing: 3)) : AnyLayout(HStackLayout(spacing: 3))
        layout {
            ForEach(values.indices, id: \.self) { index in
                let length = 4 + CGFloat(values[index]) * 16
                RoundedRectangle(cornerRadius: 1.5)
                    .frame(width: vertical ? length : 3, height: vertical ? 3 : length)
            }
        }
        .frame(width: vertical ? 20 : nil, height: vertical ? nil : 20)
        .animation(animated ? .linear(duration: 0.08) : nil, value: values)
    }
}
