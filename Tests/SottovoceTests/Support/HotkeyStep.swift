import AppKit
import CoreGraphics

/// One input a scripted `HotkeyManager` test feeds in.
enum HotkeyStep: Sendable {
    case keyDown(Int, CGEventFlags = [], autorepeat: Bool = false)
    case keyUp(Int, CGEventFlags = [])
    /// A modifier key changed: `flags` are the modifiers held afterwards.
    case flagsChanged(Int, CGEventFlags)
    /// The modifiers of a flagsChanged event seen by the Fn/Globe key monitors.
    case fnMonitor(NSEvent.ModifierFlags)
    case beginCapture
    /// Ends the capture while `held` modifiers are down on the keyboard.
    case endCapture(held: CGEventFlags)
    /// The event tap was disabled and has been enabled again.
    case tapReset
    /// Sets a new shortcut. Only shortcuts without the Globe key, so that no system monitor is installed.
    case setHotkey(keyCode: Int?, CGEventFlags)
    /// Time passes beyond the double-tap window. No recording may be left latched or held by then.
    case pause
    /// Time passes past the chord hold threshold and the double-tap window while the keys stay as they are.
    case hold
    /// Monitoring stops, as when the app quits.
    case stopMonitoring
}
