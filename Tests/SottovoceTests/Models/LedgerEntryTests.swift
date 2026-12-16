import Foundation
import Testing
@testable import Sottovoce

struct LedgerEntryTests {
    @Test func tokenEstimateIsWordsTimesOnePointThreeRoundedDown() {
        #expect(entry(text: "").tokenEstimate == 0)
        #expect(entry(text: "one two three").tokenEstimate == 3)
        #expect(entry(text: "a b c d e f g h i j").tokenEstimate == 13)
    }

    @Test(arguments: [
        (2026, 1, 1, "2026-W01"),
        (2026, 2, 2, "2026-W06"),
        (2027, 1, 1, "2026-W53"),
        (2024, 12, 30, "2025-W01"),
    ])
    func weekIdentifierFollowsIsoWeeks(year: Int, month: Int, day: Int, expected: String) {
        #expect(entry(at: date(year, month, day, 12, 0, 0)).weekIdentifier == expected)
    }

    @Test func timeStringIsTwentyFourHour() {
        #expect(entry(at: date(2026, 3, 4, 18, 5, 9)).timeString == "18:05:09")
    }

    @Test func parseDoesNotRecognizeTheFormatTheLedgerWrites() {
        let markdown = """
        # Transcription Ledger - Week 10, 2026

        ## Wednesday, March 4

        ### 09:15:00
        - **App**: Slack
        - **Duration**: 4s

        First note

        ---
        """
        #expect(LedgerEntry.parse(from: markdown, week: "2026-W10", date: date(2026, 3, 2, 0, 0, 0)).isEmpty)
    }

    @Test func parseMatchesFieldsSeparatedByBlankLines() {
        let markdown = "### 09:15:00\n\n- **App**: Slack\n\n- **Duration**: 4s\n\n\n\nFirst note\n\n---\n"
            + "### 18:30:45\n\n- **App**: Xcode\n\n- **Duration**: 12s\n\n\n\nSecond note\non two lines\n\n---"
        let entries = LedgerEntry.parse(from: markdown, week: "2026-W10", date: date(2026, 3, 2, 0, 0, 0))
        #expect(entries.map(\.text) == ["First note", "Second note\non two lines"])
        #expect(entries.map(\.appContext) == ["Slack", "Xcode"])
        #expect(entries.map(\.duration) == [4, 12])
        #expect(entries.map(\.timeString) == ["09:15:00", "18:30:45"])
    }

    @Test func parsedEntriesAllLandOnTheDayOfTheGivenDate() {
        let markdown = "### 09:15:00\n\n- **App**: Slack\n\n- **Duration**: 4s\n\n\n\nWritten on a Friday\n\n---"
        let wednesday = date(2026, 3, 4, 0, 0, 0)
        let entries = LedgerEntry.parse(from: markdown, week: "2026-W10", date: wednesday)
        #expect(entries.map(\.timestamp) == [date(2026, 3, 2, 9, 15, 0)])
    }

    @Test func parseSkipsMalformedEntries() {
        let markdown = "### 9:15\n\n- **App**: Slack\n\n- **Duration**: 4s\n\n\n\nBad time\n\n---\n"
            + "### 10:00:00\n\n- **App**: Slack\n\n- **Duration**: four\n\n\n\nBad duration\n\n---"
        #expect(LedgerEntry.parse(from: markdown, week: "2026-W10", date: Date()).isEmpty)
    }

    @Test func parseOfEmptyTextIsEmpty() {
        #expect(LedgerEntry.parse(from: "", week: "2026-W10", date: Date()).isEmpty)
    }

    @Test func codableRoundTrip() throws {
        let original = entry(text: "ciao", at: date(2026, 5, 6, 7, 8, 9))
        let decoded = try JSONDecoder().decode(LedgerEntry.self, from: JSONEncoder().encode(original))
        #expect(decoded.id == original.id)
        #expect(decoded.timestamp == original.timestamp)
        #expect(decoded.text == "ciao")
        #expect(decoded.appContext == original.appContext)
        #expect(decoded.duration == original.duration)
    }

    private func entry(text: String = "hello", at timestamp: Date = Date()) -> LedgerEntry {
        LedgerEntry(timestamp: timestamp, text: text, appContext: "Notes", duration: 3)
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int, _ second: Int) -> Date {
        let components = DateComponents(year: year, month: month, day: day, hour: hour, minute: minute, second: second)
        return Calendar(identifier: .iso8601).date(from: components)!
    }
}
