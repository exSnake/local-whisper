import CoreAudio
import Synchronization
@testable import Sottovoce

/// Output devices held in memory: a default device that a test can switch, devices a test can unplug and plug
/// back under any id, and a mute state that stays with each device's UID. A device a test names without plugging
/// it in is plugged in with the UID `device-<id>`; calls on an unplugged id throw.
final class FakeAudioOutputDevices: AudioOutputDevices, Sendable {
    private struct Devices {
        var defaultDevice: AudioDeviceID
        var plugged: [AudioDeviceID: String] = [:]
        var mutedUIDs: Set<String> = []

        mutating func plugInIfUnknown(_ device: AudioDeviceID) {
            if plugged[device] == nil {
                plugged[device] = "device-\(device)"
            }
        }

        func uid(of device: AudioDeviceID) throws -> String {
            guard let uid = plugged[device] else { throw FakeError(message: "No device \(device)") }
            return uid
        }
    }

    private let devices: Mutex<Devices>

    init(defaultDevice: AudioDeviceID) {
        var initial = Devices(defaultDevice: defaultDevice)
        initial.plugInIfUnknown(defaultDevice)
        devices = Mutex(initial)
    }

    /// Makes `device` the default output, as plugging in headphones would.
    func switchDefault(to device: AudioDeviceID) {
        devices.withLock {
            $0.plugInIfUnknown(device)
            $0.defaultDevice = device
        }
    }

    /// Mutes or unmutes `device` from outside the app.
    func setMutedExternally(_ muted: Bool, device: AudioDeviceID) {
        devices.withLock { $0.plugInIfUnknown(device) }
        try? setMuted(muted, device: device)
    }

    /// Disconnects `device`, which keeps its mute state for when it comes back.
    func unplug(_ device: AudioDeviceID) {
        _ = devices.withLock { $0.plugged.removeValue(forKey: device) }
    }

    /// Connects the device with `uid` under the id `device`.
    func plugIn(_ device: AudioDeviceID, uid: String) {
        devices.withLock { $0.plugged[device] = uid }
    }

    func defaultOutputDevice() throws -> AudioDeviceID {
        devices.withLock { $0.defaultDevice }
    }

    func uid(of device: AudioDeviceID) throws -> String {
        try devices.withLock { try $0.uid(of: device) }
    }

    func device(withUID uid: String) throws -> AudioDeviceID? {
        devices.withLock { $0.plugged.first { $0.value == uid }?.key }
    }

    func isMuted(_ device: AudioDeviceID) throws -> Bool {
        try devices.withLock { $0.mutedUIDs.contains(try $0.uid(of: device)) }
    }

    func setMuted(_ muted: Bool, device: AudioDeviceID) throws {
        try devices.withLock {
            let uid = try $0.uid(of: device)
            if muted {
                $0.mutedUIDs.insert(uid)
            } else {
                $0.mutedUIDs.remove(uid)
            }
        }
    }
}
