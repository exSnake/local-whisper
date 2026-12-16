import AVFoundation
import Testing
@testable import Sottovoce

@MainActor
struct PermissionsServiceTests {
    private let recorder = EventRecorder()

    private func makeService(
        microphone: AVAuthorizationStatus,
        userAnswers: Bool = false,
        trusted: Bool
    ) -> PermissionsService {
        PermissionsService(
            microphoneStatus: { [recorder] in
                recorder.record("microphone status")
                return microphone
            },
            requestMicrophoneAccess: { [recorder] in
                recorder.record("microphone request")
                return userAnswers
            },
            isAccessibilityTrusted: { [recorder] in
                recorder.record("accessibility")
                return trusted
            }
        )
    }

    @Test func nothingIsGrantedBeforeTheFirstCheck() {
        let service = makeService(microphone: .authorized, trusted: true)
        #expect(!service.microphoneGranted)
        #expect(!service.accessibilityGranted)
        #expect(!service.allPermissionsGranted)
        #expect(recorder.events.isEmpty)
    }

    @Test(arguments: [(true, true), (true, false), (false, true), (false, false)])
    func everyCombinationOfGrants(microphone: Bool, accessibility: Bool) async {
        let service = makeService(microphone: microphone ? .authorized : .denied, trusted: accessibility)
        await service.checkAllPermissions()

        #expect(service.microphoneGranted == microphone)
        #expect(service.accessibilityGranted == accessibility)
        #expect(service.allPermissionsGranted == (microphone && accessibility))
    }

    @Test func microphoneIsCheckedBeforeAccessibility() async {
        await makeService(microphone: .authorized, trusted: true).checkAllPermissions()
        #expect(recorder.events == ["microphone status", "accessibility"])
    }

    @Test(arguments: [true, false])
    func undecidedMicrophoneAsksTheUser(answer: Bool) async {
        let service = makeService(microphone: .notDetermined, userAnswers: answer, trusted: true)
        await service.checkAllPermissions()

        #expect(service.microphoneGranted == answer)
        #expect(recorder.events == ["microphone status", "microphone request", "accessibility"])
    }

    @Test func restrictedMicrophoneIsNotGranted() async {
        let service = makeService(microphone: .restricted, trusted: true)
        await service.checkAllPermissions()
        #expect(!service.microphoneGranted)
    }

    @Test func checkingAgainFollowsTheSystem() async {
        var trusted = false
        let service = PermissionsService(
            microphoneStatus: { .authorized },
            requestMicrophoneAccess: { false },
            isAccessibilityTrusted: { trusted }
        )
        await service.checkAllPermissions()
        #expect(!service.accessibilityGranted)

        trusted = true
        await service.checkAllPermissions()
        #expect(service.accessibilityGranted)
    }
}
