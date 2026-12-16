import SwiftUI

/// The libraries and models Sottovoce is built on, and its copyright.
struct AboutCredits: View {
    var body: some View {
        VStack(spacing: 3) {
            Text("Built with FluidAudio by FluidInference and WhisperKit by Argmax")
            Text("Parakeet Ultra: NVIDIA Parakeet TDT 0.6B v3, post-trained by moondream, CC BY 4.0")
            Text("Based on local-whisper by t2o2")
            Text("© 2026 exSnake")
                .foregroundStyle(.tertiary)
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }
}
