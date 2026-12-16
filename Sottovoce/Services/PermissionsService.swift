import Foundation
import AVFoundation
import ApplicationServices

/// Publishes whether the app holds the microphone and Accessibility permissions, as of the last check.
@MainActor
final class PermissionsService: ObservableObject {
    @Published var microphoneGranted: Bool = false
    @Published var accessibilityGranted: Bool = false
    
    private let microphoneStatus: () -> AVAuthorizationStatus
    private let requestMicrophoneAccess: () async -> Bool
    private let isAccessibilityTrusted: () -> Bool
    
    /// `microphoneStatus` reads the microphone authorization, `requestMicrophoneAccess` asks the user for it
    /// when undecided, and `isAccessibilityTrusted` tells whether the app may observe and post input events.
    init(
        microphoneStatus: @escaping () -> AVAuthorizationStatus = { AVCaptureDevice.authorizationStatus(for: .audio) },
        requestMicrophoneAccess: @escaping () async -> Bool = PermissionsService.requestSystemMicrophoneAccess,
        isAccessibilityTrusted: @escaping () -> Bool = { AXIsProcessTrusted() }
    ) {
        self.microphoneStatus = microphoneStatus
        self.requestMicrophoneAccess = requestMicrophoneAccess
        self.isAccessibilityTrusted = isAccessibilityTrusted
    }
    
    var allPermissionsGranted: Bool {
        microphoneGranted && accessibilityGranted
    }
    
    /// Reads both permissions again without asking the user for any, and publishes only what changed.
    func recheck() {
        let microphone = microphoneStatus() == .authorized
        let accessibility = isAccessibilityTrusted()
        if microphone != microphoneGranted { microphoneGranted = microphone }
        if accessibility != accessibilityGranted { accessibilityGranted = accessibility }
    }

    func checkAllPermissions() async {
        await checkMicrophonePermission()
        checkAccessibilityPermission()
    }
    
    func checkMicrophonePermission() async {
        switch microphoneStatus() {
        case .authorized:
            microphoneGranted = true
        case .notDetermined:
            microphoneGranted = await requestMicrophoneAccess()
        case .denied, .restricted:
            microphoneGranted = false
        @unknown default:
            microphoneGranted = false
        }
    }
    
    private static func requestSystemMicrophoneAccess() async -> Bool {
        await withCheckedContinuation { continuation in
            AVCaptureDevice.requestAccess(for: .audio) { granted in
                continuation.resume(returning: granted)
            }
        }
    }
    
    func checkAccessibilityPermission() {
        accessibilityGranted = isAccessibilityTrusted()
    }
}
