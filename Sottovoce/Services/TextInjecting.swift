import Foundation

/// Types text into the focused application.
protocol TextInjecting: Actor {
    /// Insert `text` by pasting it, or by typing it key by key when `useSimulateKeypresses` is set.
    /// Throws `DeliveryFailure` when the text was kept back.
    func injectText(_ text: String, useSimulateKeypresses: Bool) async throws
}
