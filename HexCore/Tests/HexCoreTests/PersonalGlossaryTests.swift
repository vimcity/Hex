import Foundation
import XCTest
@testable import HexCore

final class PersonalGlossaryTests: XCTestCase {
    func testOnlyExplicitlyEnabledEntriesAreUsed() {
        let entries = PersonalGlossary.parse("""
        #+TITLE: Glossary
        * PACMAN
        :PROPERTIES:
        :ENABLED: yes
        :ALIASES: pac-man | pac man
        :END:
        Customer-service app.
        [[file:/private/notes.org][Private source]]
        * Disabled
        :ENABLED: no
        * Candidate
        """)
        XCTAssertEqual(entries, [.init(term: "PACMAN", aliases: ["pac-man", "pac man"])])
    }

    func testVocabularyIsAvailableEvenWhenTranscriptMisspellsTerm() {
        let entries: [PersonalGlossaryEntry] = [
            .init(term: "PACMAN", aliases: ["pac-man"]),
            .init(term: "GET"), .init(term: "NOT"), .init(term: "Redis")
        ]
        XCTAssertEqual(PersonalGlossary.spellings(for: "Fix pack man", entries: entries, dictionary: []), ["PACMAN", "GET", "NOT", "Redis"])
    }

    func testDictionaryHintsAreRelevantDeduplicatedAndBounded() {
        let entries = [PersonalGlossaryEntry(term: "Jot"), .init(term: "Tenzin")]
        let rules = [WordRemapping(match: "jot app", replacement: "Jot"), .init(match: "other", replacement: "Unrelated")]
        XCTAssertEqual(PersonalGlossary.spellings(for: "Use jot app and Tenzin", entries: entries, dictionary: rules), ["Jot", "Tenzin"])
        XCTAssertEqual(PersonalGlossary.spellings(for: "Jot Tenzin", entries: entries, dictionary: [], limit: 1), ["Jot"])
        XCTAssertEqual(PersonalGlossary.spellings(for: "Jot Tenzin", entries: entries, dictionary: [], characterBudget: 4), ["Jot"])
    }

    func testPlainVocabularyIgnoresCommentsAndBlankLines() {
        let entries = PersonalGlossary.parse("# Personal terms\nQwen\n\nHerdr\n")
        XCTAssertEqual(entries, [.init(term: "Qwen"), .init(term: "Herdr")])
        let hints = PersonalGlossary.spellings(for: "I said quen", entries: entries, dictionary: [])
        XCTAssertEqual(hints, ["Qwen", "Herdr"])
    }

    func testDefinitionsAndLinksNeverReachPrompt() throws {
        let glossary = PersonalGlossary.parse("""
        * Jot
        :ENABLED: yes
        TOP SECRET MEANING
        [[file:/private/context.org][Source]]
        """)
        var settings = TranscriptCleanupSettings()
        settings.baseURL = "http://localhost:1234/v1"
        settings.model = "test"
        let request = try TranscriptCleanup.request(text: "Use Jot", settings: settings, dictionary: [], apiKey: "", glossary: glossary)
        let body = String(decoding: request.httpBody!, as: UTF8.self)
        XCTAssertTrue(body.contains("Jot"))
        XCTAssertFalse(body.contains("SECRET"))
        XCTAssertFalse(body.contains("context.org"))
    }

    func testOldCleanupSettingsDecodeWithoutGlossaryPath() throws {
        let old = #"{"isEnabled":true,"baseURL":"http://localhost:8001/v1","model":"local-splash","stylePrompt":"Old custom prompt"}"#
        let settings = try JSONDecoder().decode(TranscriptCleanupSettings.self, from: Data(old.utf8))
        XCTAssertNil(settings.glossaryPath)
        XCTAssertEqual(settings.stylePrompt, "Old custom prompt")
    }

    func testMissingGlossaryIsAnErrorButUnsetPathIsEmpty() throws {
        XCTAssertEqual(try PersonalGlossary.load(path: nil), [])
        XCTAssertThrowsError(try PersonalGlossary.load(path: "/tmp/nonexistent-hex-glossary-\(UUID()).org"))
    }

    func testInvalidBookmarkDoesNotFallBackToAnotherPath() {
        XCTAssertThrowsError(try PersonalGlossary.load(path: "/tmp/other.org", bookmark: Data("invalid".utf8)))
    }

    func testGlossaryBookmarkRoundTripsWithSettings() throws {
        var settings = HexSettings()
        settings.transcriptCleanup.glossaryPath = "/tmp/glossary.org"
        settings.transcriptCleanup.glossaryBookmark = Data("bookmark-data".utf8)
        let data = try JSONEncoder().encode(settings)
        XCTAssertEqual(try JSONDecoder().decode(HexSettings.self, from: data), settings)
    }

    func testNumbersAndInlineCodeCannotBeSilentlyChanged() throws {
        XCTAssertThrowsError(try TranscriptCleanup.validate("Use 60 threads.", originalText: "Use 50 threads."))
        XCTAssertThrowsError(try TranscriptCleanup.validate("Use new_name.", originalText: "Use `old_name`."))
        XCTAssertNoThrow(try TranscriptCleanup.validate("Use 50 threads and old_name.", originalText: "Use 50 threads and `old_name`."))
        XCTAssertNoThrow(try TranscriptCleanup.validate("1. Use 50 threads.\n2. Keep the limit.", originalText: "Use 50 threads. Keep the limit."))
    }

    func testHeavySummarizationIsRejectedForLongInput() {
        let source = Array(repeating: "a distinct requirement", count: 100).joined(separator: " ")
        XCTAssertThrowsError(try TranscriptCleanup.validate("A summary.", originalText: source))
    }
}
