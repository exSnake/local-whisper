import CoreAudio

/// The output device calls `AudioMuteService` makes: which device is the default output, the UID that names a
/// device across reconnections, the device currently connected with a UID, and its mute state.
protocol AudioOutputDevices: Sendable {
    func defaultOutputDevice() throws -> AudioDeviceID
    func uid(of device: AudioDeviceID) throws -> String
    /// The connected device with `uid`, or nil when none is connected.
    func device(withUID uid: String) throws -> AudioDeviceID?
    func isMuted(_ device: AudioDeviceID) throws -> Bool
    func setMuted(_ muted: Bool, device: AudioDeviceID) throws
}
