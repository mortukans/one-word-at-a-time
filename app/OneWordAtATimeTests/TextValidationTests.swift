import XCTest
@testable import OneWordAtATime

final class TextValidationTests: XCTestCase {
    // Family emoji built from scalars so the source file stays ASCII-safe: one grapheme cluster.
    private let family: String = "\u{1F468}\u{200D}\u{1F469}\u{200D}\u{1F467}\u{200D}\u{1F466}"

    func testValidInputHasNoIssues() {
        XCTAssertEqual(TextValidation.issues(title: "A title", body: "Some words."), [])
    }

    func testEmptyTitleAndBody() {
        XCTAssertEqual(TextValidation.issues(title: "", body: ""), [.emptyTitle, .emptyBody])
    }

    func testWhitespaceOnlyTitleAndBody() {
        XCTAssertEqual(TextValidation.issues(title: "   \n\t ", body: " \n\n\t  "), [.emptyTitle, .emptyBody])
    }

    func testBodyAtExactLimitIsValid() {
        let body: String = String(repeating: "a", count: 20_000)
        XCTAssertEqual(TextValidation.characterCount(body), 20_000)
        XCTAssertEqual(TextValidation.issues(title: "T", body: body), [])
    }

    func testBodyOneOverLimitIsRejected() {
        let body: String = String(repeating: "a", count: 20_001)
        XCTAssertEqual(TextValidation.issues(title: "T", body: body), [.bodyTooLong(20_001)])
    }

    func testTitleAtExactLimitIsValid() {
        let title: String = String(repeating: "t", count: 100)
        XCTAssertEqual(TextValidation.issues(title: title, body: "Body"), [])
    }

    func testTitleOneOverLimitIsRejected() {
        let title: String = String(repeating: "t", count: 101)
        XCTAssertEqual(TextValidation.issues(title: title, body: "Body"), [.titleTooLong(101)])
    }

    func testTitleLengthIsMeasuredAfterTrimming() {
        let title: String = "  " + String(repeating: "t", count: 100) + "  "
        XCTAssertEqual(TextValidation.issues(title: title, body: "Body"), [])
    }

    func testGraphemeCounting() {
        XCTAssertEqual(TextValidation.characterCount(family), 1)
        XCTAssertEqual(TextValidation.characterCount("e\u{0301}"), 1)
        XCTAssertEqual(TextValidation.characterCount("a" + family + "b"), 3)
        XCTAssertEqual(TextValidation.characterCount(""), 0)
    }

    func testEmojiBodyIsCountedInGraphemesNotBytes() {
        let body: String = String(repeating: family, count: 20_000)
        XCTAssertEqual(TextValidation.issues(title: "T", body: body), [])
        let tooLong: String = body + family
        XCTAssertEqual(TextValidation.issues(title: "T", body: tooLong), [.bodyTooLong(20_001)])
    }

    func testNormalizedTitle() {
        XCTAssertEqual(TextValidation.normalizedTitle("  Hello  "), "Hello")
        XCTAssertEqual(TextValidation.normalizedTitle("Line one\nLine two"), "Line one Line two")
        XCTAssertEqual(TextValidation.normalizedTitle("Line one\r\nLine two\n"), "Line one Line two")
        XCTAssertEqual(TextValidation.normalizedTitle("\n \n"), "")
    }

    func testIsNearLimit() {
        XCTAssertFalse(TextValidation.isNearLimit(String(repeating: "a", count: 17_999)))
        XCTAssertTrue(TextValidation.isNearLimit(String(repeating: "a", count: 18_000)))
        XCTAssertTrue(TextValidation.isNearLimit(String(repeating: "a", count: 20_500)))
    }

    func testCounterLabel() {
        XCTAssertEqual(TextValidation.counterLabel(String(repeating: "a", count: 1_452)), "1,452 / 20,000 characters")
        XCTAssertEqual(TextValidation.counterLabel(""), "0 / 20,000 characters")
        XCTAssertEqual(TextValidation.counterLabel(String(repeating: "a", count: 20_001)), "20,001 / 20,000 characters")
    }
}
