import CoreAudio

/// Mutes the default output device while recording and unmutes that same device afterwards.
/// It owns a mute only when it changed the device's state, and restoring touches only the device it muted.
actor AudioMuteService: SystemAudioMuting {
    private let devices: any AudioOutputDevices
    private var mutedDevice: AudioDeviceID?

    init(devices: any AudioOutputDevices) {
        self.devices = devices
    }

    func muteSystemAudio() async throws {
        guard mutedDevice == nil else { return }
        let device = try devices.defaultOutputDevice()
        guard try !devices.isMuted(device) else {
            print("[AudioMuteService] Output already muted, left as it is")
            return
        }
        try devices.setMuted(true, device: device)
        mutedDevice = device
        print("[AudioMuteService] Output muted")
    }

    func restoreSystemAudio() async throws {
        guard let device = mutedDevice else { return }
        mutedDevice = nil
        try devices.setMuted(false, device: device)
        print("[AudioMuteService] Output unmuted")
    }
}
