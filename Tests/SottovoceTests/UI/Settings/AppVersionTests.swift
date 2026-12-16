import Testing
@testable import Sottovoce

struct AppVersionTests {
    @Test func showsTheVersionAndTheBuild() {
        #expect(AppVersion(info: ["CFBundleShortVersionString": "0.4.0", "CFBundleVersion": "12"]).text == "Version 0.4.0 (12)")
    }

    @Test func buildEqualToTheVersionIsNotRepeated() {
        #expect(AppVersion(info: ["CFBundleShortVersionString": "0.4.0", "CFBundleVersion": "0.4.0"]).text == "Version 0.4.0")
    }

    @Test func outsideABundleSaysDevelopmentBuild() {
        #expect(AppVersion(info: [:]).text == "Development build")
    }
}
