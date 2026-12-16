import Foundation

/// A plain text file of timestamped diagnostic lines, kept for troubleshooting, and the console that
/// receives the lines meant for a developer watching the app run.
///
/// Callers write counts, durations, identifiers and error types. Dictated text, vocabulary terms and proxy
/// addresses never reach either sink.
struct DiagnosticLog: Sendable {
    let fileURL: URL
    /// Receives each console line; the app prints it to standard output.
    let console: @Sendable (String) -> Void

    /// The app's log, `~/Library/Logs/Sottovoce.log`, with standard output as its console.
    static let app = DiagnosticLog(
        fileURL: FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Logs/Sottovoce.log"),
        console: { print($0) }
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

    /// Writes `message` to the console and appends it to the file.
    func report(_ message: String) {
        console(message)
        append(message)
    }
}
