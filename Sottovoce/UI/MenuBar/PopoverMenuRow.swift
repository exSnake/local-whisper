import SwiftUI

/// A menu-style row of the popover: a title, its key equivalent, and the accent highlight on hover.
struct PopoverMenuRow: View {
    let title: String
    let keyEquivalent: KeyEquivalent
    let action: () -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            HStack {
                Text(title)
                Spacer()
                Text("⌘\(String(keyEquivalent.character).uppercased())")
                    .foregroundStyle(hovered ? AnyShapeStyle(Color.svOnAccent) : AnyShapeStyle(.tertiary))
            }
            .font(.system(size: PopoverMetrics.titleSize))
            .foregroundStyle(hovered ? AnyShapeStyle(Color.svOnAccent) : AnyShapeStyle(.primary))
            .padding(.horizontal, PopoverMetrics.menuRowPadding)
            .frame(height: PopoverMetrics.menuRowHeight)
            .background(
                RoundedRectangle(cornerRadius: PopoverMetrics.menuRowRadius, style: .continuous)
                    .fill(hovered ? Color.svAccent : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .keyboardShortcut(keyEquivalent, modifiers: .command)
        .onHover { hovered = $0 }
        .accessibilityLabel(title)
    }
}
