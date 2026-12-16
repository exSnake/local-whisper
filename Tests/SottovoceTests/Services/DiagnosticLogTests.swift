import Foundation
import Testing
@testable import Sottovoce

struct DiagnosticLogTests {
    private let directory = TemporaryDirectory()

    private var log: DiagnosticLog {
        DiagnosticLog(fileURL: directory.url.appendingPathComponent("Sottovoce.log"), console: { _ in })
    }

    private func lines() throws -> [String] {
        try String(contentsOf: log.fileURL, encoding: .utf8)
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map(String.init)
    }

    @Test func firstLineCreatesTheFile() throws {
        log.append("first")

        let lines = try lines()
        #expect(lines.count == 2)
        #expect(lines[0].hasSuffix("] first"))
        #expect(lines[1].isEmpty)
    }

    @Test func laterLinesAreAppendedInOrder() throws {
        log.append("first")
        log.report("second")

        let lines = try lines()
        #expect(lines.count == 3)
        #expect(lines[0].hasSuffix("] first"))
        #expect(lines[1].hasSuffix("] second"))
    }

    @Test func eachLineStartsWithAnISO8601Timestamp() throws {
        log.append("message")

        let line = try #require(try lines().first)
        let timestamp = try #require(line.split(separator: "]").first?.dropFirst())
        #expect(line.hasPrefix("["))
        #expect(ISO8601DateFormatter().date(from: String(timestamp)) != nil)
    }

    @Test func aMissingDirectoryLosesTheLineQuietly() {
        let log = DiagnosticLog(fileURL: directory.url.appendingPathComponent("missing/Sottovoce.log"), console: { _ in })
        log.append("lost")
        #expect(!FileManager.default.fileExists(atPath: log.fileURL.path))
    }
}
