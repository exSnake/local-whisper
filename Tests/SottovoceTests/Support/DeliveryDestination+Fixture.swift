import ApplicationServices
@testable import Sottovoce

extension DeliveryDestination {
    /// A destination in the application with process `app`. Elements with the same `element` number
    /// compare equal; `nil` stands for a focused element Accessibility could not read.
    static func fixture(app: pid_t, element: pid_t?) -> DeliveryDestination {
        DeliveryDestination(
            processID: app,
            bundleID: "com.sottovoce.tests.\(app)",
            focusedElement: element.map { AXUIElementCreateApplication($0) }
        )
    }
}
