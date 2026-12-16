/// One key of a shortcut as drawn on a keycap.
enum Keycap: Hashable {
    /// The Globe key, drawn with the `globe` symbol.
    case globe
    /// A modifier glyph or a key name.
    case label(String)

    /// The keycap as plain text: its label, or `Globe`.
    var text: String {
        switch self {
        case .globe: return "Globe"
        case .label(let name): return name
        }
    }

    /// The name read by VoiceOver.
    var spokenName: String {
        switch self {
        case .globe: return "Globe"
        case .label("⌃"): return "Control"
        case .label("⌥"): return "Option"
        case .label("⇧"): return "Shift"
        case .label("⌘"): return "Command"
        case .label(let name): return name
        }
    }
}
