/// Puts the hotkey aside while the user records a new shortcut, so the recorder sees every key.
///
/// Each `beginShortcutCapture()` is paired with one `endShortcutCapture()`. Main actor only.
@MainActor
protocol ShortcutCaptureControl: AnyObject {
    /// Stops acting on the hotkey and cancels one held at this moment.
    func beginShortcutCapture()
    /// Acts on the hotkey again.
    func endShortcutCapture()
}
