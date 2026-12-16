import Foundation

/// A plain text file of timestamped diagnostic lines, kept for troubleshooting.
struct DiagnosticLog: Sendable {
    let fileURL: URL

    /// The app's log, `~/Library/Logs/Sottovoce.log`.
    static let app = DiagnosticLog(
        fileURL: FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Logs/Sottovoce.log")
    )

    /// Appends `message` as one line prefixed by an ISO 8601 timestamp, creating the file when it is missing.
    /// Write failures are ignored.
    func append(_ message: String) {
        let timestamp = ISO8601DateFormatter().string(from: Date())
        guard let data = "[\(timestamp)] \(message)\n".data(using: .utf8) else { return }
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            try? data.write(to: fileURL)
            return
        }
        if let handle = try? FileHandle(forWritingTo: fileURL) {
            handle.seekToEndOfFile()
            handle.write(data)
            handle.closeFile()
        }
    }

    /// Prints `message` to standard output and appends it to the file.
    func report(_ message: String) {
        print(message)
        append(message)
    }
}
