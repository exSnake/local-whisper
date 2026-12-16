import CoreAudio

/// Mutes the default output device while recording and unmutes that same device afterwards.
/// It owns a mute only when it changed the device's state, and restoring touches only the devices it muted,
/// found by UID wherever they are connected. A device it cannot unmute stays owned, so a later restore retries it;
/// the restore throws the first failure after trying every owned device.
actor AudioMuteService: SystemAudioMuting {
    private let devices: any AudioOutputDevices
    private var mutedDeviceUIDs: [String] = []

    init(devices: any AudioOutputDevices) {
        self.devices = devices
    }

    func muteSystemAudio() async throws {
        let device = try devices.defaultOutputDevice()
        let uid = try devices.uid(of: device)
        let owned = mutedDeviceUIDs.contains(uid)
        guard try !devices.isMuted(device) else {
            if !owned {
                print("[AudioMuteService] Output already muted, left as it is")
            }
            return
        }
        try devices.setMuted(true, device: device)
        if !owned {
            mutedDeviceUIDs.append(uid)
        }
        print("[AudioMuteService] Output muted")
    }

    func restoreSystemAudio() async throws {
        var firstFailure: (any Error)?
        mutedDeviceUIDs = mutedDeviceUIDs.filter { uid in
            do {
                try unmute(uid)
                return false
            } catch {
                firstFailure = firstFailure ?? error
                return true
            }
        }
        if let firstFailure {
            throw firstFailure
        }
    }

    private func unmute(_ uid: String) throws {
        guard let device = try devices.device(withUID: uid) else {
            throw AudioMuteError.mutedDeviceDisconnected
        }
        try devices.setMuted(false, device: device)
        print("[AudioMuteService] Output unmuted")
    }
}
