import Foundation
import Testing

/// Reads every string literal in the UI layer's sources, leaving out log lines, and checks what the user
/// can see.
struct UserVisibleStringTests {
    private static let uiDirectory = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Sottovoce/UI")

    private static func literals() throws -> [(file: String, text: String)] {
        let files = FileManager.default.enumerator(at: uiDirectory, includingPropertiesForKeys: nil)?
            .compactMap { $0 as? URL }
            .filter { $0.pathExtension == "swift" } ?? []
        let literal = try Regex(#""((?:[^"\\]|\\.)*)""#)
        return try files.flatMap { file in
            try String(contentsOf: file, encoding: .utf8)
                .split(separator: "\n")
                .filter { !$0.contains("print(") && !$0.contains("Logger") && !$0.contains("log(") }
                .flatMap { line in line.matches(of: literal).map { (file.lastPathComponent, String(line[$0.range].dropFirst().dropLast())) } }
        }
    }

    @Test func theUILayerHasStringsToCheck() throws {
        #expect(try Self.literals().count > 50)
    }

    @Test func noStringNamesTheOldProduct() throws {
        let offending = try Self.literals().filter { $0.text.range(of: "local ?whisper", options: [.regularExpression, .caseInsensitive]) != nil && !$0.text.contains("local-whisper by t2o2") }
        #expect(offending.isEmpty, "\(offending)")
    }

    @Test func noStringContainsAnEmoji() throws {
        let offending = try Self.literals().filter { $0.text.unicodeScalars.contains { $0.properties.isEmojiPresentation } }
        #expect(offending.isEmpty, "\(offending)")
    }

    @Test func noStringIsARawModelID() throws {
        let offending = try Self.literals().filter { $0.text.contains("openai_whisper") || $0.text.contains("fluidaudio_") }
        #expect(offending.isEmpty, "\(offending)")
    }
}
