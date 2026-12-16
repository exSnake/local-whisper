import SwiftUI

/// The thin accent bar of a model download.
struct ModelProgressBar: View {
    let fraction: Double

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(.quaternary)
                Capsule()
                    .fill(Color.svAccent)
                    .frame(width: proxy.size.width * min(max(fraction, 0), 1))
            }
        }
        .frame(height: 4)
        .padding(.vertical, 3)
        .accessibilityElement()
        .accessibilityLabel("Download")
        .accessibilityValue("\(Int((fraction * 100).rounded(.down))) percent")
    }
}
