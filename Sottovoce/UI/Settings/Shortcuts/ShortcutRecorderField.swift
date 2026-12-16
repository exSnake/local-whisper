import SwiftUI

struct ShortcutRecorderField: NSViewRepresentable {
    @Binding var isRecording: Bool
    let shortcuts: ShortcutController

    func makeNSView(context: Context) -> ShortcutRecorderNSView {
        let view = ShortcutRecorderNSView(session: ShortcutRecordingSession(capture: shortcuts.capture))
        view.onShortcutRecorded = { keyCode, modifiers in
            shortcuts.apply(Shortcut(keyCode: keyCode, modifiers: modifiers))
            isRecording = false
        }
        view.onCancel = {
            isRecording = false
        }
        return view
    }

    static func dismantleNSView(_ nsView: ShortcutRecorderNSView, coordinator: ()) {
        nsView.tearDown()
    }

    func updateNSView(_ nsView: ShortcutRecorderNSView, context: Context) {
        if isRecording {
            DispatchQueue.main.async {
                nsView.window?.makeFirstResponder(nsView)
                nsView.startMonitoring()
            }
        } else {
            nsView.stopMonitoring()
        }
    }
}
