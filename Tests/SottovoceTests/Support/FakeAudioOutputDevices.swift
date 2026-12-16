import CoreAudio
import Synchronization
@testable import Sottovoce

/// Output devices held in memory: a default device that a test can switch, and a mute state per device.
final class FakeAudioOutputDevices: AudioOutputDevices, Sendable {
    private struct Devices {
        var defaultDevice: AudioDeviceID
        var muted: Set<AudioDeviceID> = []
    }

    private let devices: Mutex<Devices>

    init(defaultDevice: AudioDeviceID) {
        devices = Mutex(Devices(defaultDevice: defaultDevice))
    }

    /// Makes `device` the default output, as plugging in headphones would.
    func switchDefault(to device: AudioDeviceID) {
        devices.withLock { $0.defaultDevice = device }
    }

    /// Mutes or unmutes `device` from outside the app.
    func setMutedExternally(_ muted: Bool, device: AudioDeviceID) {
        try? setMuted(muted, device: device)
    }

    func defaultOutputDevice() throws -> AudioDeviceID {
        devices.withLock { $0.defaultDevice }
    }

    func isMuted(_ device: AudioDeviceID) throws -> Bool {
        devices.withLock { $0.muted.contains(device) }
    }

    func setMuted(_ muted: Bool, device: AudioDeviceID) throws {
        devices.withLock {
            if muted {
                $0.muted.insert(device)
            } else {
                $0.muted.remove(device)
            }
        }
    }
}
