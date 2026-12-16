import Foundation

/// Types text into the focused application.
protocol TextInjecting: Actor {
    /// Insert `text` by pasting it, or by typing it key by key when `useSimulateKeypresses` is set.
    /// `isDestinationUnchanged` is asked before anything reaches the application, again right before a paste and
    /// before each typed character; once it answers `false` nothing more is sent.
    /// Throws `DeliveryFailure` when the text was kept back, even if typing had already sent part of it.
    func injectText(
        _ text: String,
        useSimulateKeypresses: Bool,
        isDestinationUnchanged: @escaping @Sendable () async -> Bool
    ) async throws
}
