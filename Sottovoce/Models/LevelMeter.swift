import Foundation

/// Microphone loudness for an on-screen meter, normalized to 0...1 between -55 dB and -15 dB.
/// The level rises at once and falls with a decay of 0.7 per chunk, so short syllables stay visible.
/// A level is emitted at most every 40 ms of the times passed in; the first chunk after `reset()` always emits.
struct LevelMeter {
    private static let floorDecibels: Float = -55
    private static let ceilingDecibels: Float = -15
    private static let decay: Float = 0.7
    private static let interval: Duration = .milliseconds(40)

    private var smoothedLevel: Float = 0
    private var lastEmission: ContinuousClock.Instant?

    /// Folds the loudness of `samples`, captured at `now`, into the smoothed level.
    /// Returns the level to show, or nil when the chunk is empty or the last emission is under 40 ms old.
    mutating func level(of samples: [Float], at now: ContinuousClock.Instant) -> Float? {
        guard !samples.isEmpty else { return nil }

        let meanSquare = samples.reduce(Float(0)) { $0 + $1 * $1 } / Float(samples.count)
        let decibels = 10 * log10(max(meanSquare, 1e-12))
        let range = Self.ceilingDecibels - Self.floorDecibels
        let level = min(max((decibels - Self.floorDecibels) / range, 0), 1)

        if level > smoothedLevel {
            smoothedLevel = level
        } else {
            smoothedLevel = smoothedLevel * Self.decay + level * (1 - Self.decay)
        }

        if let lastEmission, now - lastEmission < Self.interval {
            return nil
        }
        lastEmission = now
        return smoothedLevel
    }

    /// Returns to silence and lets the next chunk emit at once.
    mutating func reset() {
        smoothedLevel = 0
        lastEmission = nil
    }
}
