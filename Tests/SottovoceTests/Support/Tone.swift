import Foundation

/// Constant-magnitude samples whose RMS sits at a chosen level in dB full scale.
enum Tone {
    static func samples(atDecibels decibels: Float, count: Int = 1_600) -> [Float] {
        Array(repeating: pow(10, decibels / 20), count: count)
    }
}
