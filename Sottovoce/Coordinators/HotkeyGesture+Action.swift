import Foundation

extension HotkeyGesture {
    /// What the caller should do with the recording.
    enum Action: Equatable {
        case start
        case stopAndTranscribe
        case cancel
    }
}
