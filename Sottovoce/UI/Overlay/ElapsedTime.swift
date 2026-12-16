import SwiftUI

/// Minutes and seconds since the recording started.
struct ElapsedTime: View {
    let start: Date
    
    var body: some View {
        TimelineView(.periodic(from: start, by: 1)) { context in
            let seconds = max(Int(context.date.timeIntervalSince(start)), 0)
            Text(String(format: "%d:%02d", seconds / 60, seconds % 60))
                .monospacedDigit()
                .foregroundStyle(Color.white.opacity(0.8))
                .frame(minWidth: 28, alignment: .leading)
        }
    }
}
