import SwiftUI

/// The Presets pull-down: picks one of the preset shortcuts, with the one in use checked.
struct PresetsMenu: View {
    let current: ShortcutPreset?
    let apply: (Shortcut) -> Void

    var body: some View {
        Menu("Presets") {
            ForEach(ShortcutPreset.all) { preset in
                Toggle(preset.title, isOn: Binding(
                    get: { preset == current },
                    set: { _ in apply(preset.shortcut) }
                ))
            }
        }
        .menuStyle(.button)
        .buttonStyle(.bordered)
        .tint(.primary)
        .fixedSize()
        .accessibilityLabel("Presets")
    }
}
