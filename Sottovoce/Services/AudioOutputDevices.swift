import CoreAudio

/// The output device calls `AudioMuteService` makes: which device is the default output, and its mute state.
protocol AudioOutputDevices: Sendable {
    func defaultOutputDevice() throws -> AudioDeviceID
    func isMuted(_ device: AudioDeviceID) throws -> Bool
    func setMuted(_ muted: Bool, device: AudioDeviceID) throws
}
