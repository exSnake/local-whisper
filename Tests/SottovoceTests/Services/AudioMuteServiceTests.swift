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

    @Test func aRestoreThatFailedIsRetriedWhenTheDeviceComesBack() async throws {
        let devices = FakeAudioOutputDevices(defaultDevice: speakers)
        let service = AudioMuteService(devices: devices)

        try await service.muteSystemAudio()
        devices.unplug(speakers)
        await #expect(throws: (any Error).self) { try await service.restoreSystemAudio() }
        devices.plugIn(speakers, uid: "device-\(speakers)")
        #expect(try devices.isMuted(speakers))
        try await service.restoreSystemAudio()

        #expect(try !devices.isMuted(speakers))
    }

    @Test func aDeviceBackUnderAnotherIDIsUnmutedThere() async throws {
        let devices = FakeAudioOutputDevices(defaultDevice: speakers)
        let service = AudioMuteService(devices: devices)
        let speakersAgain: AudioDeviceID = 43

        try await service.muteSystemAudio()
        devices.unplug(speakers)
        await #expect(throws: (any Error).self) { try await service.restoreSystemAudio() }
        devices.plugIn(speakersAgain, uid: "device-\(speakers)")
        try await service.restoreSystemAudio()

        #expect(try !devices.isMuted(speakersAgain))
    }

    @Test func anotherDeviceGivenTheMutedIDIsLeftAlone() async throws {
        let devices = FakeAudioOutputDevices(defaultDevice: speakers)
        let service = AudioMuteService(devices: devices)

        try await service.muteSystemAudio()
        devices.unplug(speakers)
        devices.plugIn(speakers, uid: "display-audio")
        devices.setMutedExternally(true, device: speakers)
        await #expect(throws: (any Error).self) { try await service.restoreSystemAudio() }

        #expect(try devices.isMuted(speakers))
    }

    @Test func aNewDefaultIsMutedAndRestoredWhileAnEarlierDeviceWaits() async throws {
        let devices = FakeAudioOutputDevices(defaultDevice: speakers)
        let service = AudioMuteService(devices: devices)

        try await service.muteSystemAudio()
        devices.unplug(speakers)
        await #expect(throws: (any Error).self) { try await service.restoreSystemAudio() }
        devices.switchDefault(to: headphones)
        try await service.muteSystemAudio()
        #expect(try devices.isMuted(headphones))
        await #expect(throws: (any Error).self) { try await service.restoreSystemAudio() }
        #expect(try !devices.isMuted(headphones))

        devices.plugIn(speakers, uid: "device-\(speakers)")
        try await service.restoreSystemAudio()
        #expect(try !devices.isMuted(speakers))
    }
}
