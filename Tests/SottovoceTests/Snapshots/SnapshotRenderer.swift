import AppKit
import SwiftUI

/// Renders views offscreen to PNG files, in the light and dark appearance, for visual review.
/// It writes only when `SOTTOVOCE_SNAPSHOTS` names an output directory; snapshot tests are
/// skipped otherwise.
@MainActor
enum SnapshotRenderer {
    /// Whether the environment asks for snapshots.
    nonisolated static var isEnabled: Bool {
        ProcessInfo.processInfo.environment["SOTTOVOCE_SNAPSHOTS"]?.isEmpty == false
    }

    /// Writes `<name>-light.png` and `<name>-dark.png` of `view` on `background`, at the size the view fits.
    static func write<Content: View>(_ view: Content, name: String, background: NSColor = .windowBackgroundColor) throws {
        let directory = URL(fileURLWithPath: ProcessInfo.processInfo.environment["SOTTOVOCE_SNAPSHOTS"] ?? NSTemporaryDirectory())
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        for (suffix, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
            let data = try render(view, appearance: NSAppearance(named: appearance)!, background: background)
            try data.write(to: directory.appendingPathComponent("\(name)-\(suffix).png"))
        }
    }

    private static func render<Content: View>(_ view: Content, appearance: NSAppearance, background: NSColor) throws -> Data {
        _ = NSApplication.shared
        let host = NSHostingView(rootView: view.background(Color(nsColor: background)))
        let window = NSWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false)
        window.appearance = appearance
        window.contentView = host
        window.setContentSize(host.fittingSize)
        host.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        guard let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { throw SnapshotError.noBitmap }
        appearance.performAsCurrentDrawingAppearance {
            host.cacheDisplay(in: host.bounds, to: bitmap)
        }
        guard let png = bitmap.representation(using: .png, properties: [:]) else { throw SnapshotError.noBitmap }
        return png
    }

    enum SnapshotError: Error {
        case noBitmap
    }
}
