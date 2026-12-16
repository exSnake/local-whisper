import CoreAudio
import Testing
@testable import Sottovoce

@Suite(.timeLimit(.minutes(1)))
struct AudioMuteServiceTests {
    private let speakers: AudioDeviceID = 41
    private let headphones: AudioDeviceID = 42

    @Test func restoreUnmutesTheDeviceItMuted() async throws {
        let devices = FakeAudioOutputDevices(defaultDevice: speakers)
        let service = AudioMuteService(devices: devices)

        try await service.muteSystemAudio()
        #expect(try devices.isMuted(speakers))
        try await service.restoreSystemAudio()

        #expect(try !devices.isMuted(speakers))
    }

    @Test func restoreAfterADeviceSwitchUnmutesTheOriginalDeviceAndLeavesTheNewOneAlone() async throws {
        let devices = FakeAudioOutputDevices(defaultDevice: speakers)
        devices.setMutedExternally(true, device: headphones)
        let service = AudioMuteService(devices: devices)

        try await service.muteSystemAudio()
        devices.switchDefault(to: headphones)
        try await service.restoreSystemAudio()

        #expect(try !devices.isMuted(speakers))
        #expect(try devices.isMuted(headphones))
    }

    @Test func anAlreadyMutedDeviceStaysMuted() async throws {
        let devices = FakeAudioOutputDevices(defaultDevice: speakers)
        devices.setMutedExternally(true, device: speakers)
        let service = AudioMuteService(devices: devices)

        try await service.muteSystemAudio()
        try await service.restoreSystemAudio()

        #expect(try devices.isMuted(speakers))
    }

    @Test func restoreWithoutAMuteChangesNothing() async throws {
        let devices = FakeAudioOutputDevices(defaultDevice: speakers)
        devices.setMutedExternally(true, device: speakers)
        let service = AudioMuteService(devices: devices)

        try await service.restoreSystemAudio()

        #expect(try devices.isMuted(speakers))
    }

    @Test func aSecondRestoreLeavesALaterMuteAlone() async throws {
        let devices = FakeAudioOutputDevices(defaultDevice: speakers)
        let service = AudioMuteService(devices: devices)

        try await service.muteSystemAudio()
        try await service.restoreSystemAudio()
        devices.setMutedExternally(true, device: speakers)
        try await service.restoreSystemAudio()

        #expect(try devices.isMuted(speakers))
    }
}
