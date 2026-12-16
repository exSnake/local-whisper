import Foundation

/// A source of captured audio for `AudioCaptureService`, started and stopped once per recording.
protocol AudioInput: AnyObject {
    /// Starts capturing and hands each chunk, already at 16 kHz mono, to `deliver`
    /// on a thread of the input's choosing until `stop()`. Throws when capture cannot start.
    func start(deliver: @escaping @Sendable ([Float]) -> Void) throws
    /// Stops capturing. A chunk still delivered after it returns is discarded by the caller.
    func stop()
}
