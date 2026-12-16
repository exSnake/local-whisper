import Foundation

/// Types text into the focused application.
protocol TextInjecting: Actor {
    /// Insert `text` by pasting it, or by typing it key by key when `useSimulateKeypresses` is set.
    func injectText(_ text: String, useClipboardFallback: Bool, useSimulateKeypresses: Bool) async throws
}
