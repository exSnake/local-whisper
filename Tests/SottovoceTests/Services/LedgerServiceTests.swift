import Foundation
import Testing
@testable import Sottovoce

struct LedgerServiceTests {
    private let directory = TemporaryDirectory()
    private var ledgerURL: URL { directory.url.appendingPathComponent("ledger") }

    @Test func defaultLocationIsInDocuments() {
        #expect(LedgerService.defaultBasePath.path.hasSuffix("Documents/Sottovoce/ledger"))
    }

    @Test func createsItsDirectory() async {
        _ = await makeLedger()
        #expect(FileManager.default.fileExists(atPath: ledgerURL.path))
    }

    @Test func firstEntryOfAWeekStartsAFileWithHeaders() async throws {
        let ledger = await makeLedger()
        let entry = entry("Buongiorno", app: "Slack", duration: 4.9, at: date(2026, 3, 4, 9, 15, 0))

        try await ledger.append(entry)

        #expect(try contents(of: "2026-W10") == """
        # Transcription Ledger - Week 10, 2026

        ## \(entry.dayOfWeek)

        ### 09:15:00
        - **App**: Slack
        - **Duration**: 4s

        Buongiorno

        ---
        """)
    }

    @Test func entriesOfTheSameDayShareTheDayHeader() async throws {
        let ledger = await makeLedger()
        try await ledger.append(entry("one", at: date(2026, 3, 4, 9, 0, 0)))
        try await ledger.append(entry("two", at: date(2026, 3, 4, 10, 0, 0)))

        let text = try contents(of: "2026-W10")
        #expect(text.components(separatedBy: "\n## ").count == 2)
        #expect(text.hasSuffix("one\n\n---\n### 10:00:00\n- **App**: Notes\n- **Duration**: 3s\n\ntwo\n\n---"))
    }

    @Test func newDayGetsItsOwnHeader() async throws {
        let ledger = await makeLedger()
        let tuesday = entry("one", at: date(2026, 3, 3, 9, 0, 0))
        let thursday = entry("two", at: date(2026, 3, 5, 9, 0, 0))
        try await ledger.append(tuesday)
        try await ledger.append(thursday)

        let text = try contents(of: "2026-W10")
        #expect(text.contains("\n---\n## \(thursday.dayOfWeek)\n\n### 09:00:00"))
    }

    @Test func aNewLedgerRepeatsTheDayHeaderOfTheDayAlreadyInTheFile() async throws {
        let day = date(2026, 3, 4, 9, 0, 0)
        try await makeLedger().append(entry("one", at: day))
        try await makeLedger().append(entry("two", at: day))

        #expect(try contents(of: "2026-W10").components(separatedBy: "## \(entry("", at: day).dayOfWeek)").count == 3)
    }

    @Test func eachIsoWeekHasItsOwnFile() async throws {
        let ledger = await makeLedger()
        try await ledger.append(entry("a", at: date(2027, 1, 1, 9, 0, 0)))
        try await ledger.append(entry("b", at: date(2026, 2, 2, 9, 0, 0)))
        try "not a ledger".write(to: ledgerURL.appendingPathComponent("notes.txt"), atomically: true, encoding: .utf8)

        #expect(try await ledger.getAllWeeks() == ["2026-W06", "2026-W53"])
        #expect(try contents(of: "2026-W53").hasPrefix("# Transcription Ledger - Week 53, 2026\n"))
    }

    @Test func entriesWrittenByTheLedgerAreNotReadBack() async throws {
        let ledger = await makeLedger()
        try await ledger.append(entry("hello", at: date(2026, 3, 4, 9, 0, 0)))

        #expect(try await ledger.getEntries(for: "2026-W10").isEmpty)
        #expect(try await ledger.getAllEntries().isEmpty)
    }

    @Test func missingOrMalformedWeekHasNoEntries() async throws {
        let ledger = await makeLedger()
        try "### 09:00:00".write(to: ledgerURL.appendingPathComponent("someday.md"), atomically: true, encoding: .utf8)

        #expect(try await ledger.getEntries(for: "2026-W01").isEmpty)
        #expect(try await ledger.getEntries(for: "someday").isEmpty)
    }

    @Test func entryCountCountsEveryEntryHeadingMarker() async throws {
        let ledger = await makeLedger()
        try await ledger.append(entry("plain", at: date(2026, 3, 4, 9, 0, 0)))
        try await ledger.append(entry("mentions ### inside", at: date(2026, 3, 4, 10, 0, 0)))
        try await ledger.append(entry("next week", at: date(2026, 3, 9, 9, 0, 0)))

        #expect(try await ledger.getEntryCount() == 4)
    }

    /// A ledger whose own directory creation has already happened, so it cannot run after the test.
    private func makeLedger() async -> LedgerService {
        let ledger = LedgerService(basePath: ledgerURL)
        let deadline = Date().addingTimeInterval(2)
        while !FileManager.default.fileExists(atPath: ledgerURL.path), Date() < deadline {
            try? await Task.sleep(for: .milliseconds(5))
        }
        return ledger
    }

    private func contents(of week: String) throws -> String {
        try String(contentsOf: ledgerURL.appendingPathComponent("\(week).md"), encoding: .utf8)
    }

    private func entry(_ text: String, app: String = "Notes", duration: TimeInterval = 3, at timestamp: Date) -> LedgerEntry {
        LedgerEntry(timestamp: timestamp, text: text, appContext: app, duration: duration)
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int, _ second: Int) -> Date {
        let components = DateComponents(year: year, month: month, day: day, hour: hour, minute: minute, second: second)
        return Calendar(identifier: .iso8601).date(from: components)!
    }
}
