import Testing
@testable import Sottovoce

struct AccessibilityPermissionNameTests {
    @Test(arguments: [15, 26])
    func systemSettingsSaysAccessibilityBeforeTheRename(_ majorVersion: Int) {
        let name = AccessibilityPermissionName(majorVersion: majorVersion)

        #expect(name == .accessibility)
        #expect(name.title == "Accessibility")
        #expect(name.missingStatus == "Needs Accessibility access")
    }

    @Test(arguments: [27, 28])
    func systemSettingsSaysDeviceControlAndDataAccessFromTheRename(_ majorVersion: Int) {
        let name = AccessibilityPermissionName(majorVersion: majorVersion)

        #expect(name == .deviceControlAndDataAccess)
        #expect(name.title == "Device Control and Data Access")
        #expect(name.missingStatus == "Needs Device Control and Data Access")
    }
}
