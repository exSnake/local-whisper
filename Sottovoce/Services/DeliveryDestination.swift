import ApplicationServices

/// Where dictated text is meant to land: the frontmost application and, when Accessibility exposes it,
/// its focused element.
struct DeliveryDestination {
    let processID: pid_t?
    let bundleID: String?
    /// `nil` when Accessibility could not read the focused element.
    let focusedElement: AXUIElement?

    /// Whether `other` is the same destination. Focused elements are compared only when both sides
    /// could read one; otherwise the frontmost application alone decides.
    func isSame(as other: DeliveryDestination) -> Bool {
        guard processID == other.processID, bundleID == other.bundleID else { return false }
        guard let focusedElement, let otherElement = other.focusedElement else { return true }
        return CFEqual(focusedElement, otherElement)
    }
}
