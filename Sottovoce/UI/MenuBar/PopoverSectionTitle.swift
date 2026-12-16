import SwiftUI

/// The small caption above a group of the popover.
struct PopoverSectionTitle: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: PopoverMetrics.statusSize, weight: .semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 2)
            .accessibilityAddTraits(.isHeader)
    }
}
