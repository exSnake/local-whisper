import SwiftUI

/// A filled accent button with its label in `svOnAccent`, readable on the accent in both appearances.
struct AccentButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(Color.svOnAccent)
            .padding(.horizontal, 10)
            .frame(height: 22)
            .background(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(Color.svAccent)
                    .opacity(configuration.isPressed ? 0.8 : 1)
            )
            .contentShape(Rectangle())
    }
}

extension ButtonStyle where Self == AccentButtonStyle {
    /// A filled accent button.
    static var accent: AccentButtonStyle { AccentButtonStyle() }
}
