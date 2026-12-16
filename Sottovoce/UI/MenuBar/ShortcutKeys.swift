import SwiftUI

/// The dictation shortcut as a row of keycaps.
struct ShortcutKeys: View {
    let keycaps: [Keycap]

    var body: some View {
        HStack(spacing: PopoverMetrics.keycapGap) {
            ForEach(Array(keycaps.enumerated()), id: \.offset) { _, keycap in
                KeycapLabel(keycap: keycap)
            }
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Shortcut")
        .accessibilityValue(keycaps.map(\.spokenName).joined(separator: " "))
    }
}
