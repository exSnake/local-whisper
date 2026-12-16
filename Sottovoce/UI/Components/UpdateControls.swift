/// What the popover's update row and the About pane's update controls show.
struct UpdateControls: Equatable {
    /// Whether "Check for Updates…" is enabled; false while a check runs.
    let canCheck: Bool
    /// The state of the automatic checks toggle.
    let checksAutomatically: Bool
}
