/// The name System Settings gives the Accessibility permission under Privacy & Security, which
/// changes with the macOS major version. The API keeps calling it Accessibility.
enum AccessibilityPermissionName: Equatable, Sendable {
    case accessibility
    case deviceControlAndDataAccess

    /// The first macOS major version that lists the permission as Device Control and Data Access.
    static let renamedInMajorVersion = 27

    /// The name on the macOS release with the given major version.
    init(majorVersion: Int) {
        self = majorVersion >= Self.renamedInMajorVersion ? .deviceControlAndDataAccess : .accessibility
    }

    /// The name as System Settings shows it.
    var title: String {
        switch self {
        case .accessibility: "Accessibility"
        case .deviceControlAndDataAccess: "Device Control and Data Access"
        }
    }

    /// The status line while the permission is missing.
    var missingStatus: String {
        switch self {
        case .accessibility: "Needs Accessibility access"
        case .deviceControlAndDataAccess: "Needs Device Control and Data Access"
        }
    }
}
