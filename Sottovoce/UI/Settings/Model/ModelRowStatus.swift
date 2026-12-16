import SwiftUI

/// "Loaded", or the load progress of the saved model.
struct ModelRowStatus: View {
    let status: ModelListState.Status

    var body: some View {
        switch status {
        case .none:
            EmptyView()
        case .loaded:
            Text("Loaded")
                .font(.caption)
                .foregroundStyle(Color.svAccent)
        case .loading(let percent):
            HStack(spacing: 6) {
                ModelProgressBar(fraction: Double(percent) / 100)
                    .frame(width: SettingsMetrics.modelProgressWidth)
                Text("\(percent)%")
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(Color.svAccent)
            }
        }
    }
}
