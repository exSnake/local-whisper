import Foundation

enum AudioMuteError: LocalizedError {
    case failedToGetDevice(OSStatus)
    case failedToIdentifyDevice(OSStatus)
    case mutedDeviceDisconnected
    case failedToGetMuteState(OSStatus)
    case failedToSetMuteState(OSStatus)
    
    var errorDescription: String? {
        switch self {
        case .failedToGetDevice(let status):
            return "Failed to get default output device (error: \(status))"
        case .failedToIdentifyDevice(let status):
            return "Failed to identify the output device (error: \(status))"
        case .mutedDeviceDisconnected:
            return "The muted output device is disconnected"
        case .failedToGetMuteState(let status):
            return "Failed to get mute state (error: \(status))"
        case .failedToSetMuteState(let status):
            return "Failed to set mute state (error: \(status))"
        }
    }
}
