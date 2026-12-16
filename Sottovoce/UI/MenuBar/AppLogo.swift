import SwiftUI

/// The Sottovoce logo: the glyph in ink on the teal gradient square.
struct AppLogo: View {
    let size: CGFloat

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.225, style: .continuous)
            .fill(LinearGradient.svIcon)
            .overlay {
                Image(nsImage: MenuBarGlyph.templateImage(height: size * 0.72))
                    .renderingMode(.template)
                    .foregroundStyle(Color.svIconInk)
            }
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
