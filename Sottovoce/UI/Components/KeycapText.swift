import SwiftUI

/// The dictation shortcut as one line of text, with the Globe key drawn as the `globe` symbol.
struct KeycapText: View {
    let keycaps: [Keycap]

    var body: some View {
        keycaps.map(Self.piece).reduce(Text(verbatim: ""), +)
            .accessibilityLabel(keycaps.map(\.spokenName).joined(separator: " "))
    }

    private static func piece(_ keycap: Keycap) -> Text {
        switch keycap {
        case .globe: return Text(Image(systemName: "globe"))
        case .label(let label): return Text(verbatim: label)
        }
    }
}
