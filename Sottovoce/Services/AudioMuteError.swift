import Foundation

enum AudioMuteError: LocalizedError {
    case failedToGetDevice(OSStatus)
    case failedToGetMuteState(OSStatus)
    case failedToSetMuteState(OSStatus)
    
    var errorDescription: String? {
        switch self {
        case .failedToGetDevice(let status):
            return "Failed to get default output device (error: \(status))"
        case .failedToGetMuteState(let status):
            return "Failed to get mute state (error: \(status))"
        case .failedToSetMuteState(let status):
            return "Failed to set mute state (error: \(status))"
        }
    }
}
