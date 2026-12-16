import SwiftUI

/// "Loaded", the download progress or "Loading" of the model being loaded, or that a model loads next.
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
        case .loading:
            Text("Loading")
                .font(.caption)
                .foregroundStyle(Color.svAccent)
        case .downloading(let percent):
            HStack(spacing: 6) {
                ModelProgressBar(fraction: Double(percent) / 100)
                    .frame(width: SettingsMetrics.modelProgressWidth)
                Text("\(percent)%")
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(Color.svAccent)
            }
        case .pending:
            Text("Loads next")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}
