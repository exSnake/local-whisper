import SwiftUI

/// A menu-style row of the popover: a title, its key equivalent if it has one, and the accent
/// highlight on hover. A disabled row is dimmed and ignores the hover.
struct PopoverMenuRow: View {
    let title: String
    var keyEquivalent: KeyEquivalent? = nil
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled
    @State private var hovered = false

    private var highlighted: Bool {
        hovered && isEnabled
    }

    var body: some View {
        Button(action: action) {
            HStack {
                Text(title)
                Spacer()
                if let keyEquivalent {
                    Text("⌘\(String(keyEquivalent.character).uppercased())")
                        .foregroundStyle(highlighted ? AnyShapeStyle(Color.svOnAccent) : AnyShapeStyle(.tertiary))
                }
            }
            .font(.system(size: PopoverMetrics.titleSize))
            .foregroundStyle(titleStyle)
            .padding(.horizontal, PopoverMetrics.menuRowPadding)
            .frame(height: PopoverMetrics.menuRowHeight)
            .background(
                RoundedRectangle(cornerRadius: PopoverMetrics.menuRowRadius, style: .continuous)
                    .fill(highlighted ? Color.svAccent : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .modifier(CommandShortcut(key: keyEquivalent))
        .onHover { hovered = $0 }
        .accessibilityLabel(title)
    }

    private var titleStyle: AnyShapeStyle {
        if highlighted { return AnyShapeStyle(Color.svOnAccent) }
        return isEnabled ? AnyShapeStyle(.primary) : AnyShapeStyle(.tertiary)
    }
}

/// Binds Command plus `key` to the button it modifies, when there is a key.
private struct CommandShortcut: ViewModifier {
    let key: KeyEquivalent?

    func body(content: Content) -> some View {
        if let key {
            content.keyboardShortcut(key, modifiers: .command)
        } else {
            content
        }
    }
}
