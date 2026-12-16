import CoreAudio

/// `AudioOutputDevices` on the system's CoreAudio hardware properties.
struct CoreAudioOutputDevices: AudioOutputDevices {
    func defaultOutputDevice() throws -> AudioDeviceID {
        var deviceID = AudioDeviceID(0)
        var propertySize = UInt32(MemoryLayout<AudioDeviceID>.size)
        var propertyAddress = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &propertyAddress,
            0,
            nil,
            &propertySize,
            &deviceID
        )
        guard status == noErr else {
            throw AudioMuteError.failedToGetDevice(status)
        }
        return deviceID
    }

    func isMuted(_ device: AudioDeviceID) throws -> Bool {
        var muted: UInt32 = 0
        var propertySize = UInt32(MemoryLayout<UInt32>.size)
        var propertyAddress = Self.muteAddress
        let status = AudioObjectGetPropertyData(device, &propertyAddress, 0, nil, &propertySize, &muted)
        guard status == noErr else {
            throw AudioMuteError.failedToGetMuteState(status)
        }
        return muted != 0
    }

    func setMuted(_ muted: Bool, device: AudioDeviceID) throws {
        var muteValue: UInt32 = muted ? 1 : 0
        var propertyAddress = Self.muteAddress
        let status = AudioObjectSetPropertyData(
            device,
            &propertyAddress,
            0,
            nil,
            UInt32(MemoryLayout<UInt32>.size),
            &muteValue
        )
        guard status == noErr else {
            throw AudioMuteError.failedToSetMuteState(status)
        }
    }

    private static let muteAddress = AudioObjectPropertyAddress(
        mSelector: kAudioDevicePropertyMute,
        mScope: kAudioDevicePropertyScopeOutput,
        mElement: kAudioObjectPropertyElementMain
    )
}
