import AppKit

/// Reads the frontmost application from `NSWorkspace` and its focused element through Accessibility.
/// It never asks for Accessibility access: without it the focused element is reported unreadable.
@MainActor
struct FocusedDestinationProbe: DestinationProbe {
    private static let messagingTimeout: Float = 0.25

    func current() -> DeliveryDestination {
        let application = NSWorkspace.shared.frontmostApplication
        return DeliveryDestination(
            processID: application?.processIdentifier,
            bundleID: application?.bundleIdentifier,
            focusedElement: focusedElement()
        )
    }

    private func focusedElement() -> AXUIElement? {
        let systemWide = AXUIElementCreateSystemWide()
        // Typing asks between characters, so an unresponsive application must not stall it.
        AXUIElementSetMessagingTimeout(systemWide, Self.messagingTimeout)
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(systemWide, kAXFocusedUIElementAttribute as CFString, &value) == .success,
              let value,
              CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return unsafeDowncast(value, to: AXUIElement.self)
    }
}
