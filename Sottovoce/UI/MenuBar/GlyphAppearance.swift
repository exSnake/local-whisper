import AppKit

/// How the status item button draws the glyph for a status tone. The glyph's shape never changes.
struct GlyphAppearance: Equatable {
    /// Tint of the template image; nil keeps the menu bar's own colour.
    let tint: NSColor?
    /// Whether the button shows the glyph dimmed.
    let dimmed: Bool

    init(tone: MenuBarStatus.Tone) {
        switch tone {
        case .ready: (tint, dimmed) = (nil, false)
        case .busy: (tint, dimmed) = (nil, true)
        case .recording: (tint, dimmed) = (SottovoceColor.record, false)
        case .transcribing: (tint, dimmed) = (SottovoceColor.accent, false)
        case .attention: (tint, dimmed) = (.systemOrange, false)
        }
    }

    /// Applies the appearance and the status line to the status item button.
    @MainActor
    func apply(to button: NSStatusBarButton, accessibilityLabel: String) {
        button.contentTintColor = tint
        button.appearsDisabled = dimmed
        button.setAccessibilityLabel(accessibilityLabel)
    }
}
