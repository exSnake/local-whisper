import Foundation
import AVFoundation
import AppKit
@preconcurrency import ApplicationServices

/// Handles checking and requesting macOS permissions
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
    
    func checkAllPermissions() async {
        await checkMicrophonePermission()
        checkAccessibilityPermission()
    }
    
    // MARK: - Microphone Permission
    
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
    
    // MARK: - Accessibility Permission
    
    func checkAccessibilityPermission() {
        accessibilityGranted = isAccessibilityTrusted()
    }
    
    func requestAccessibilityPermission() {
        // This opens System Preferences to the Accessibility pane
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        AXIsProcessTrustedWithOptions(options)
    }
    
    // MARK: - Open System Settings
    
    func openMicrophoneSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone") {
            NSWorkspace.shared.open(url)
        }
    }
}
