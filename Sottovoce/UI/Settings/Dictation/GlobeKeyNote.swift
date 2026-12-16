import SwiftUI

/// How to free the Globe key for dictation, with a link to Keyboard settings.
struct GlobeKeyNote: View {
    let openKeyboardSettings: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("In System Settings > Keyboard, set “Press \(Image(systemName: "globe")) key to” to “Do Nothing”.")
                .accessibilityLabel("In System Settings > Keyboard, set “Press Globe key to” to “Do Nothing”.")
            Button("Open Keyboard Settings", action: openKeyboardSettings)
                .buttonStyle(.link)
                .foregroundStyle(Color.svAccent)
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
