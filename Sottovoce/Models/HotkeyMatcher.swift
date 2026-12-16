import Carbon.HIToolbox
import CoreGraphics

/// Follows the dictation shortcut through tap events, the Fn/Globe key monitors, shortcut capture
/// and tap resets, and decides what each input means for the hotkey.
///
/// A key shortcut claims its key press when exactly its modifiers are held, Fn aside, consumes that press,
/// its repeats and its release, and reports one `down` and one `up`. A release is consumed only
/// when its press was. Events of a modifier-only shortcut are never consumed; pressing a key or an
/// extra modifier while it is held reports `cancel` and blocks it until every modifier is released.
/// While it is held, or released with nothing since (its release unanswered), any other input
/// reports `cancel` once and forgets it: a key pressed or released, a modifier key outside the shortcut
/// (Fn/Globe, Caps Lock included), an Fn/Globe key monitor report, a tap reset, a capture, stopping
/// and rebinding. A held one also blocks it until every modifier is released. The shortcut's own
/// modifier keys, whatever flags they carry, never interrupt it.
/// A Globe shortcut claims an Fn press under the same exact modifier rule, from the tap or the Fn/Globe
/// key monitors; an Fn press refused for its modifiers keeps both from claiming until Fn is released.
/// While it is held, another modifier pressed reports `cancel` and one of its modifiers released reports
/// `up`; either keeps it from claiming until Fn is released. The tap consumes the release of an Fn press it claimed
/// only while no modifier change carrying Fn has passed since, so other apps see Fn released whenever they saw it held.
/// While a shortcut is being captured nothing is consumed and nothing is reported.
struct HotkeyMatcher {
    /// The shortcut followed. Assigning keeps every held state; `rebind(to:)` is the user's change.
    var shortcut: Shortcut
    /// Whether a new shortcut is being recorded.
    private(set) var isCapturing = false

    private var isKeyDown = false
    /// Whether the shortcut key's last fresh press was claimed and its release is still due.
    private var hotkeyKeyHeld = false
    /// Set when the held modifiers are part of another shortcut, until every modifier is released.
    private var modifierChordBlocked = false
    /// Whether a modifier-only shortcut was released and no key or new press has followed.
    private var chordReleaseUnanswered = false
    /// Whether Fn/Globe is physically held. Set only by the Fn key's own flagsChanged events,
    /// because keys on the Fn layer, such as arrows and function keys, also carry the Fn flag.
    private var fnKeyHeld = false
    /// Whether the Fn/Globe key monitors saw Fn pressed alone and not yet released.
    private var fnKeyWasPressed = false
    /// Set when Fn was pressed with modifiers other than the Globe shortcut's, or the modifiers changed
    /// while it was held, until Fn is released.
    private var globePressRefused = false
    /// Whether the tap consumed the last Fn press and no modifier change carrying Fn has passed since,
    /// so other apps have not seen Fn held and its release is consumed too.
    private var globePressHidden = false

    init(shortcut: Shortcut) {
        self.shortcut = shortcut
    }

    /// Whether `event` must be consumed, and the transition it caused. Decided at once, so the tap
    /// can answer synchronously.
    mutating func handle(_ event: HotkeyEvent) -> Outcome {
        guard !isCapturing else { return .pass }
        if event.kind == .flagsChanged {
            trackFnKey(event)
        }
        guard let keyCode = shortcut.keyCode else {
            return handleModifierChord(event)
        }

        switch event.kind {
        case .keyDown:
            return keyDown(event, shortcutKey: keyCode)
        case .keyUp:
            return keyUp(event, shortcutKey: keyCode)
        case .flagsChanged:
            return modifiersChanged(event)
        }
    }

    /// The callback for a flagsChanged event seen by the Fn/Globe key monitors. `fnPressed` tells
    /// whether Fn is held and `otherModifiersHeld` whether Control, Option, Shift or Command are.
    /// Only Fn pressed alone counts, and a press already reported by the tap is not reported again.
    mutating func handleFnMonitor(fnPressed: Bool, otherModifiersHeld: Bool) -> Callback? {
        guard !isCapturing else { return nil }
        if shortcut.keyCode == nil {
            return fnPressed ? interruptPendingChord(blocking: isKeyDown) : nil
        }
        if !fnPressed {
            globePressRefused = false
        }
        if fnPressed && !fnKeyWasPressed && admitsGlobePress(withExactModifiers: !otherModifiersHeld) {
            fnKeyWasPressed = true
            guard !isKeyDown else { return nil }
            isKeyDown = true
            return .down
        }
        if !fnPressed && fnKeyWasPressed {
            fnKeyWasPressed = false
            guard isKeyDown else { return nil }
            isKeyDown = false
            return .up
        }
        return nil
    }

    /// Stop acting on the hotkey while a new shortcut is recorded. Returns `cancel` when a hotkey was held.
    mutating func beginCapture() -> Callback? {
        guard !isCapturing else { return nil }
        let pendingChord = interruptPendingChord(blocking: false)
        isCapturing = true
        hotkeyKeyHeld = false
        globePressHidden = false
        modifierChordBlocked = false
        fnKeyHeld = false
        fnKeyWasPressed = false
        globePressRefused = false
        guard isKeyDown else { return pendingChord }
        isKeyDown = false
        return .cancel
    }

    /// Act on the hotkey again. `heldModifiers` are the modifiers down on the keyboard at this moment:
    /// they belong to the shortcut just recorded, so they block a modifier-only shortcut until released.
    mutating func endCapture(heldModifiers: CGEventFlags) {
        guard isCapturing else { return }
        isCapturing = false
        hotkeyKeyHeld = false
        globePressHidden = false
        fnKeyHeld = false
        fnKeyWasPressed = false
        globePressRefused = false
        modifierChordBlocked = !heldModifiers.intersection(Shortcut.chordModifiers).isEmpty
    }

    /// Drop the held state after the tap was disabled, since events may have been missed.
    /// Returns `cancel` for a pending modifier-only shortcut, and `up` when another hotkey was held.
    mutating func resetHeldState() -> Callback? {
        let pendingChord = interruptPendingChord(blocking: false)
        hotkeyKeyHeld = false
        globePressHidden = false
        modifierChordBlocked = false
        fnKeyHeld = false
        guard isKeyDown else { return pendingChord }
        isKeyDown = false
        return .up
    }

    /// Forget the held state as monitoring stops. Returns `cancel` when a modifier-only shortcut is
    /// held or its release is unanswered; a held key or Globe shortcut is forgotten without a report.
    mutating func stop() -> Callback? {
        let pendingChord = interruptPendingChord(blocking: false)
        isKeyDown = false
        hotkeyKeyHeld = false
        globePressHidden = false
        modifierChordBlocked = false
        fnKeyHeld = false
        globePressRefused = false
        return pendingChord
    }

    /// Follow `newShortcut` from now on. Returns `cancel` when a hotkey was held, or a modifier-only
    /// release is unanswered: the gesture belongs to the old shortcut.
    mutating func rebind(to newShortcut: Shortcut) -> Callback? {
        let releaseUnanswered = chordReleaseUnanswered
        chordReleaseUnanswered = false
        if newShortcut.usesGlobeKey != shortcut.usesGlobeKey {
            fnKeyWasPressed = false
            globePressRefused = false
        }
        shortcut = newShortcut
        modifierChordBlocked = false
        hotkeyKeyHeld = false
        globePressHidden = false
        guard isKeyDown else { return releaseUnanswered ? .cancel : nil }
        isKeyDown = false
        return .cancel
    }

    private mutating func keyDown(_ event: HotkeyEvent, shortcutKey: UInt16) -> Outcome {
        guard event.keyCode == shortcutKey else { return .pass }
        if event.isAutorepeat {
            return hotkeyKeyHeld ? .consume : .pass
        }
        guard hasRequiredModifiers(event.flags) else {
            hotkeyKeyHeld = false
            return .pass
        }
        hotkeyKeyHeld = true
        guard !isKeyDown else { return .consume }
        isKeyDown = true
        return Outcome(consumed: true, transition: .keyPressed)
    }

    private mutating func keyUp(_ event: HotkeyEvent, shortcutKey: UInt16) -> Outcome {
        guard event.keyCode == shortcutKey && hotkeyKeyHeld else { return .pass }
        hotkeyKeyHeld = false
        guard isKeyDown else { return .consume }
        isKeyDown = false
        return Outcome(consumed: true, transition: .keyReleased)
    }

    private mutating func modifiersChanged(_ event: HotkeyEvent) -> Outcome {
        if shortcut.usesGlobeKey {
            return globeModifiersChanged(event)
        }
        guard isKeyDown && !hasRequiredModifiers(event.flags) else { return .pass }
        isKeyDown = false
        return Outcome(consumed: false, transition: .keyModifiersReleased)
    }

    private mutating func globeModifiersChanged(_ event: HotkeyEvent) -> Outcome {
        guard event.flags.contains(.maskSecondaryFn) else {
            return globeFnReleased()
        }
        let outcome = globeModifiersChangedWithFnHeld(event)
        if !outcome.consumed {
            globePressHidden = false
        }
        return outcome
    }

    private mutating func globeModifiersChangedWithFnHeld(_ event: HotkeyEvent) -> Outcome {
        let exactModifiers = hasRequiredModifiers(event.flags)
        guard isKeyDown else {
            guard admitsGlobePress(withExactModifiers: exactModifiers) else { return .pass }
            isKeyDown = true
            globePressHidden = true
            return Outcome(consumed: true, transition: .globePressed)
        }
        guard !exactModifiers else { return .pass }
        isKeyDown = false
        globePressRefused = true
        let held = event.flags.intersection(Shortcut.chordModifiers)
        let required = shortcut.modifiers.intersection(Shortcut.chordModifiers)
        let transition: Transition = held.isSuperset(of: required) ? .globeCancelledByModifier : .globeModifiersReleased
        return Outcome(consumed: false, transition: transition)
    }

    private mutating func globeFnReleased() -> Outcome {
        globePressRefused = false
        let releaseHidden = globePressHidden
        globePressHidden = false
        guard isKeyDown else { return releaseHidden ? .consume : .pass }
        isKeyDown = false
        return Outcome(consumed: releaseHidden, transition: .globeReleased)
    }

    /// Whether a fresh Fn press counts as the Globe shortcut. A press with other modifiers is refused,
    /// and so is every Fn press after it until Fn is released.
    private mutating func admitsGlobePress(withExactModifiers exactModifiers: Bool) -> Bool {
        if !exactModifiers {
            globePressRefused = true
        }
        return !globePressRefused
    }

    /// Follow the physical Fn/Globe key from a flagsChanged event.
    private mutating func trackFnKey(_ event: HotkeyEvent) {
        let hasFn = event.flags.contains(.maskSecondaryFn)
        if Shortcut.isGlobeKey(event.keyCode) {
            fnKeyHeld = hasFn
        } else if !hasFn {
            fnKeyHeld = false
        }
    }

    /// Track a modifier-only shortcut. A held Fn/Globe key counts as an extra modifier.
    private mutating func handleModifierChord(_ event: HotkeyEvent) -> Outcome {
        var held = event.flags.intersection(Shortcut.chordModifiers)
        if fnKeyHeld {
            held.insert(.maskSecondaryFn)
        }
        let required = shortcut.modifiers.intersection(Shortcut.chordModifiers)

        switch event.kind {
        case .keyDown, .keyUp:
            if isKeyDown {
                isKeyDown = false
                modifierChordBlocked = true
                return Outcome(consumed: false, transition: .chordCancelledByKey)
            }
            if event.kind == .keyDown && !held.isEmpty {
                modifierChordBlocked = true
            }
            guard chordReleaseUnanswered else { return .pass }
            chordReleaseUnanswered = false
            return Outcome(consumed: false, transition: .chordTapInterruptedByKey)

        case .flagsChanged:
            if held.isEmpty {
                modifierChordBlocked = false
            }
            if !isShortcutModifierKey(event.keyCode) && (isKeyDown || chordReleaseUnanswered) {
                let transition: Transition = isKeyDown ? .chordCancelledByModifier : .chordTapInterruptedByKey
                _ = interruptPendingChord(blocking: isKeyDown || !held.isEmpty)
                return Outcome(consumed: false, transition: transition)
            }
            if isKeyDown {
                guard held != required else { return .pass }
                isKeyDown = false
                guard held.isSuperset(of: required) else {
                    chordReleaseUnanswered = true
                    return Outcome(consumed: false, transition: .chordReleased)
                }
                modifierChordBlocked = true
                return Outcome(consumed: false, transition: .chordCancelledByModifier)
            }
            guard held == required && !modifierChordBlocked else { return .pass }
            chordReleaseUnanswered = false
            isKeyDown = true
            return Outcome(consumed: false, transition: .chordPressed)
        }
    }

    /// Forgets a modifier-only shortcut that is held or whose release is unanswered, and returns
    /// `cancel` when there was one. `blocking` keeps it from being pressed again until every modifier is released.
    private mutating func interruptPendingChord(blocking: Bool) -> Callback? {
        guard shortcut.keyCode == nil && (isKeyDown || chordReleaseUnanswered) else { return nil }
        isKeyDown = false
        chordReleaseUnanswered = false
        if blocking {
            modifierChordBlocked = true
        }
        return .cancel
    }

    /// Whether `keyCode` is the left or right key of one of the shortcut's modifiers.
    private func isShortcutModifierKey(_ keyCode: UInt16) -> Bool {
        let keys: [(CGEventFlags, [Int])] = [
            (.maskCommand, [kVK_Command, kVK_RightCommand]), (.maskAlternate, [kVK_Option, kVK_RightOption]),
            (.maskControl, [kVK_Control, kVK_RightControl]), (.maskShift, [kVK_Shift, kVK_RightShift]),
        ]
        return keys.contains { flag, codes in
            shortcut.modifiers.contains(flag) && codes.contains(Int(keyCode))
        }
    }

    /// Whether `flags` hold exactly the shortcut's Control, Option, Shift and Command. Fn is ignored,
    /// because keys on the Fn layer of Apple keyboards, such as function keys, carry it when pressed.
    private func hasRequiredModifiers(_ flags: CGEventFlags) -> Bool {
        flags.intersection(Shortcut.chordModifiers) == shortcut.modifiers.intersection(Shortcut.chordModifiers)
    }
}
