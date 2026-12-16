import CoreGraphics
import Testing
@testable import Sottovoce

struct OverlayPlacementTests {
    private let area = CGRect(x: 0, y: 25, width: 1000, height: 800)

    // MARK: Persistence

    @Test func standardIsTheCenterOfTheBottomOfThePrimaryDisplay() {
        #expect(OverlayPlacement.standard == OverlayPlacement(edge: .bottom, fraction: 0.5, screenID: nil))
    }

    @Test func loadsTheStandardPlacementWhenNothingIsSaved() {
        let store = IsolatedDefaults()
        #expect(OverlayPlacement.load(from: store.defaults) == .standard)
    }

    @Test func saveThenLoadRoundTrips() {
        let store = IsolatedDefaults()
        let placement = OverlayPlacement(edge: .right, fraction: 0.25, screenID: "SCREEN-UUID")
        placement.save(to: store.defaults)

        #expect(store.defaults.string(forKey: "overlayEdge") == "right")
        #expect(store.defaults.double(forKey: "overlayPosition") == 0.25)
        #expect(store.defaults.string(forKey: "overlayScreen") == "SCREEN-UUID")
        #expect(OverlayPlacement.load(from: store.defaults) == placement)
    }

    @Test func savingThePrimaryDisplayRemovesTheScreenKey() {
        let store = IsolatedDefaults()
        OverlayPlacement(edge: .left, fraction: 0.5, screenID: "SCREEN-UUID").save(to: store.defaults)
        OverlayPlacement(edge: .left, fraction: 0.5, screenID: nil).save(to: store.defaults)
        #expect(store.defaults.object(forKey: "overlayScreen") == nil)
    }

    @Test func savedFractionIsClampedOnLoad() {
        let store = IsolatedDefaults()
        store.defaults.set("bottom", forKey: "overlayEdge")
        store.defaults.set(1.7, forKey: "overlayPosition")
        #expect(OverlayPlacement.load(from: store.defaults).fraction == 1)
        store.defaults.set(-0.2, forKey: "overlayPosition")
        #expect(OverlayPlacement.load(from: store.defaults).fraction == 0)
    }

    @Test func savedEdgeWithoutFractionIsCentered() {
        let store = IsolatedDefaults()
        store.defaults.set("left", forKey: "overlayEdge")
        #expect(OverlayPlacement.load(from: store.defaults) == OverlayPlacement(edge: .left, fraction: 0.5, screenID: nil))
    }

    @Test func unknownEdgeLoadsTheStandardPlacement() {
        let store = IsolatedDefaults()
        store.defaults.set("top", forKey: "overlayEdge")
        store.defaults.set(0.1, forKey: "overlayPosition")
        #expect(OverlayPlacement.load(from: store.defaults) == .standard)
    }

    // MARK: Pill frame

    @Test func bottomPillSitsAboveTheBottomEdgeAtItsFraction() {
        let frame = OverlayPlacement(edge: .bottom, fraction: 0.5, screenID: nil).pillFrame(size: CGSize(width: 156, height: 32), in: area)
        #expect(frame == CGRect(x: 422, y: 37, width: 156, height: 32))
    }

    @Test func bottomPillIsKeptInsideTheEnds() {
        let size = CGSize(width: 156, height: 32)
        #expect(OverlayPlacement(edge: .bottom, fraction: 0, screenID: nil).pillFrame(size: size, in: area).minX == 12)
        #expect(OverlayPlacement(edge: .bottom, fraction: 1, screenID: nil).pillFrame(size: size, in: area).maxX == 988)
    }

    @Test func leftPillHugsTheLeftEdge() {
        let frame = OverlayPlacement(edge: .left, fraction: 0.5, screenID: nil).pillFrame(size: CGSize(width: 32, height: 128), in: area)
        #expect(frame == CGRect(x: 12, y: 361, width: 32, height: 128))
    }

    @Test func rightPillHugsTheRightEdgeAndIsKeptInsideTheEnds() {
        let size = CGSize(width: 32, height: 128)
        let top = OverlayPlacement(edge: .right, fraction: 1, screenID: nil).pillFrame(size: size, in: area)
        let bottom = OverlayPlacement(edge: .right, fraction: 0, screenID: nil).pillFrame(size: size, in: area)
        #expect(top == CGRect(x: 956, y: 685, width: 32, height: 128))
        #expect(bottom.minY == 37)
    }

    @Test func pillFrameFollowsAnOffsetDisplay() {
        let secondDisplay = CGRect(x: 1440, y: 0, width: 1920, height: 1080)
        let frame = OverlayPlacement(edge: .bottom, fraction: 0.25, screenID: nil).pillFrame(size: CGSize(width: 44, height: 12), in: secondDisplay)
        #expect(frame == CGRect(x: 1898, y: 12, width: 44, height: 12))
    }

    @Test func pillWiderThanTheAreaIsCentered() {
        let narrow = CGRect(x: 0, y: 0, width: 100, height: 100)
        let frame = OverlayPlacement(edge: .bottom, fraction: 0.9, screenID: nil).pillFrame(size: CGSize(width: 156, height: 32), in: narrow)
        #expect(frame.midX == 50)
    }

    // MARK: Snapping

    @Test func snapsToTheBottomEdge() {
        let placement = OverlayPlacement.nearest(to: CGPoint(x: 500, y: 40), in: area, screenID: "S")
        #expect(placement == OverlayPlacement(edge: .bottom, fraction: 0.5, screenID: "S"))
    }

    @Test func snapsToTheLeftEdge() {
        let placement = OverlayPlacement.nearest(to: CGPoint(x: 5, y: 425), in: area, screenID: nil)
        #expect(placement == OverlayPlacement(edge: .left, fraction: 0.5, screenID: nil))
    }

    @Test func snapsToTheRightEdge() {
        let placement = OverlayPlacement.nearest(to: CGPoint(x: 990, y: 225), in: area, screenID: nil)
        #expect(placement == OverlayPlacement(edge: .right, fraction: 0.25, screenID: nil))
    }

    @Test func nearTheTopTheLeftEdgeWinsATie() {
        let placement = OverlayPlacement.nearest(to: CGPoint(x: 500, y: 805), in: area, screenID: nil)
        #expect(placement.edge == .left)
        #expect(placement.fraction == 0.975)
    }

    @Test func pointOutsideTheAreaSnapsToTheClosestEdgeLineWithAClampedFraction() {
        let placement = OverlayPlacement.nearest(to: CGPoint(x: 1200, y: -300), in: area, screenID: nil)
        #expect(placement == OverlayPlacement(edge: .right, fraction: 0, screenID: nil))
    }

    @Test func emptyAreaSnapsToTheMiddleOfTheLeftEdge() {
        let placement = OverlayPlacement.nearest(to: .zero, in: .zero, screenID: nil)
        #expect(placement == OverlayPlacement(edge: .left, fraction: 0.5, screenID: nil))
    }
}
