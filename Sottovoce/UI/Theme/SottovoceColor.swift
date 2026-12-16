import AppKit
import SwiftUI

/// The colour tokens of the Sottovoce identity, shared by the popover, the menu bar glyph and the
/// on-screen indicator. Tokens with two values follow the light or dark appearance they are drawn in.
enum SottovoceColor {
    /// Toggles, selection, progress, the loaded checkmark and the transcribing glyph tint.
    static let accent = dynamic(light: 0x167D79, dark: 0x70F3CC)
    /// Text and marks drawn on `accent`.
    static let onAccent = dynamic(light: 0xFFFBEF, dark: 0x042934)
    /// Top and bottom of the gradient behind the logo and the icon squares.
    static let iconTop = fixed(0x167D79)
    static let iconBottom = fixed(0x042934)
    /// Symbols drawn inside the icon squares.
    static let iconInk = fixed(0xFFFBEF)
    /// Warning text. Warning icons use `NSColor.systemOrange`.
    static let warning = dynamic(light: 0xB76100, dark: 0xFFB340)
    /// The recording dot and the recording glyph tint.
    static let record = NSColor.systemRed
    /// Fill of the dictation capsule, laid over its blur at the opacity each surface chooses.
    static let stripTint = fixed(0x1E1E21)
    /// Fill, text, glyph and border of the dictation capsule while it shows an error.
    static let stripErrorTint = fixed(0x482C08).withAlphaComponent(0.88)
    static let stripErrorText = fixed(0xFFD08A)
    static let stripErrorGlyph = fixed(0xFFB340)
    static let stripErrorStroke = fixed(0xFFB340).withAlphaComponent(0.5)
    /// Text and marks on the dictation capsule outside the error state.
    static let stripForeground = fixed(0xF5F5F7)

    private static func fixed(_ hex: Int) -> NSColor {
        NSColor(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }

    private static func dynamic(light: Int, dark: Int) -> NSColor {
        let lightColor = fixed(light)
        let darkColor = fixed(dark)
        return NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? darkColor : lightColor
        }
    }
}

extension Color {
    /// SwiftUI colours of the `SottovoceColor` tokens.
    static let svAccent = Color(nsColor: SottovoceColor.accent)
    static let svOnAccent = Color(nsColor: SottovoceColor.onAccent)
    static let svIconInk = Color(nsColor: SottovoceColor.iconInk)
    static let svWarning = Color(nsColor: SottovoceColor.warning)
    static let svRecord = Color(nsColor: SottovoceColor.record)
    static let svStripForeground = Color(nsColor: SottovoceColor.stripForeground)
    static let svStripErrorTint = Color(nsColor: SottovoceColor.stripErrorTint)
    static let svStripErrorText = Color(nsColor: SottovoceColor.stripErrorText)
    static let svStripErrorGlyph = Color(nsColor: SottovoceColor.stripErrorGlyph)
    static let svStripErrorStroke = Color(nsColor: SottovoceColor.stripErrorStroke)
    /// The capsule fill at `opacity`.
    static func svStripTint(opacity: Double) -> Color {
        Color(nsColor: SottovoceColor.stripTint).opacity(opacity)
    }
}

extension LinearGradient {
    /// The gradient behind the logo and the icon squares.
    static let svIcon = LinearGradient(
        colors: [Color(nsColor: SottovoceColor.iconTop), Color(nsColor: SottovoceColor.iconBottom)],
        startPoint: .top,
        endPoint: .bottom
    )
}
