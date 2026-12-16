import Testing
@testable import Sottovoce

@MainActor
struct OverlayModelTests {
    @Test func startsWithOneSilentLevelPerBar() {
        let model = OverlayModel()
        #expect(model.levels == Array(repeating: 0, count: OverlayMetrics.barCount))
        #expect(model.edge == .bottom)
        #expect(model.state == .idle)
        #expect(model.recordingStartedAt == nil)
    }

    @Test func pushLevelDropsTheOldest() {
        let model = OverlayModel()
        for level in 1...10 {
            model.pushLevel(Float(level))
        }
        #expect(model.levels == [3, 4, 5, 6, 7, 8, 9, 10])
    }

    @Test func resetLevelsClearsTheHistory() {
        let model = OverlayModel()
        model.pushLevel(0.7)
        model.resetLevels()
        #expect(model.levels == Array(repeating: 0, count: OverlayMetrics.barCount))
    }
}
