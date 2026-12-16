import Foundation
import Testing
@testable import Sottovoce

struct UpdateFeedTests {
    private let app = URL(fileURLWithPath: "/Applications/Sottovoce.app")
    private let feed = "https://github.com/exSnake/sottovoce/releases/latest/download/appcast.xml"
    private let key = "test-public-key"

    @Test func aBundledAppWithAFeedAndAKeyHasAFeed() {
        let found = UpdateFeed(info: ["SUFeedURL": feed, "SUPublicEDKey": key], bundleURL: app)

        #expect(found?.url == URL(string: feed))
    }

    @Test func noFeedURLMeansNoFeed() {
        #expect(UpdateFeed(info: ["SUPublicEDKey": key], bundleURL: app) == nil)
    }

    @Test func noPublicKeyMeansNoFeed() {
        #expect(UpdateFeed(info: ["SUFeedURL": feed], bundleURL: app) == nil)
        #expect(UpdateFeed(info: ["SUFeedURL": feed, "SUPublicEDKey": ""], bundleURL: app) == nil)
    }

    @Test func anEmptyOrInvalidFeedURLMeansNoFeed() {
        #expect(UpdateFeed(info: ["SUFeedURL": "", "SUPublicEDKey": key], bundleURL: app) == nil)
        #expect(UpdateFeed(info: ["SUFeedURL": "appcast.xml", "SUPublicEDKey": key], bundleURL: app) == nil)
    }

    @Test func aBareExecutableHasNoFeed() {
        let debugBuild = URL(fileURLWithPath: "/tmp/sottovoce/.build/debug")

        #expect(UpdateFeed(info: ["SUFeedURL": feed, "SUPublicEDKey": key], bundleURL: debugBuild) == nil)
    }
}
