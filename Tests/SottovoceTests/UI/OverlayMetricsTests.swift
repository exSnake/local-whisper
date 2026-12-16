import CoreGraphics
import Testing
@testable import Sottovoce

struct OverlayMetricsTests {
    @Test func edgeInsetClearsTheShadow() {
        #expect(OverlayMetrics.shadowPadding == 10)
        #expect(OverlayMetrics.edgeInset == 12)
        #expect(OverlayMetrics.barCount == 8)
    }

    @Test func onlyTheBottomEdgeIsHorizontal() {
        #expect(!OverlayEdge.bottom.isVertical)
        #expect(OverlayEdge.left.isVertical)
        #expect(OverlayEdge.right.isVertical)
    }

    @Test(arguments: [
        (OverlayEdge.bottom, TranscriptionState.idle, false, CGSize(width: 44, height: 12)),
        (.left, .idle, false, CGSize(width: 12, height: 44)),
        (.right, .idle, false, CGSize(width: 12, height: 44)),
        (.bottom, .idle, true, CGSize(width: 96, height: 28)),
        (.left, .idle, true, CGSize(width: 32, height: 32)),
        (.bottom, .recording, false, CGSize(width: 156, height: 32)),
        (.bottom, .recording, true, CGSize(width: 156, height: 32)),
        (.right, .recording, false, CGSize(width: 32, height: 128)),
        (.bottom, .transcribing, false, CGSize(width: 172, height: 32)),
        (.left, .transcribing, false, CGSize(width: 32, height: 84)),
    ])
    func pillSize(edge: OverlayEdge, state: TranscriptionState, isHovering: Bool, expected: CGSize) {
        #expect(OverlayMetrics.pillSize(edge: edge, state: state, isHovering: isHovering) == expected)
    }

    @Test func shortErrorUsesTheMinimumLength() {
        #expect(OverlayMetrics.pillSize(edge: .bottom, state: .error(""), isHovering: false) == CGSize(width: 120, height: 32))
        #expect(OverlayMetrics.pillSize(edge: .left, state: .error(""), isHovering: false) == CGSize(width: 32, height: 120))
    }

    @Test func longErrorIsCappedPerOrientation() {
        let message = String(repeating: "Microphone unavailable ", count: 10)
        #expect(OverlayMetrics.pillSize(edge: .bottom, state: .error(message), isHovering: false) == CGSize(width: 280, height: 32))
        #expect(OverlayMetrics.pillSize(edge: .right, state: .error(message), isHovering: false) == CGSize(width: 32, height: 220))
    }

    @Test func mediumErrorGrowsWithItsText() {
        let short = OverlayMetrics.pillSize(edge: .bottom, state: .error("Model not loaded"), isHovering: false).width
        let longer = OverlayMetrics.pillSize(edge: .bottom, state: .error("Model not loaded, please wait"), isHovering: false).width
        #expect(short > 120)
        #expect(longer > short)
        #expect(longer <= 280)
    }

    @Test func errorTextLengthLeavesRoomForGlyphAndPadding() {
        #expect(OverlayMetrics.errorTextLength(forPillLength: 120) == 74)
        #expect(OverlayMetrics.errorTextLength(forPillLength: 280) == 234)
        #expect(OverlayMetrics.errorTextLength(forPillLength: 10) == 0)
    }
}
