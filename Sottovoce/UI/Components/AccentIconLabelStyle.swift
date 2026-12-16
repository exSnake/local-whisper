import SwiftUI

/// A label whose icon is drawn in the accent and whose title keeps the surrounding style.
struct AccentIconLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 6) {
            configuration.icon
                .foregroundStyle(Color.svAccent)
                .imageScale(.small)
            configuration.title
        }
    }
}
