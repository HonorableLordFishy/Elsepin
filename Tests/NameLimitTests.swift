import XCTest
@testable import SessionPresentation

final class NameLimitTests: XCTestCase {
    func testBoundaryAcceptsBelowAndAtTheCapAndRejectsOneOver() {
        let below = String(repeating: "a", count: NameLimit.maximumCharacters - 1)
        let at = String(repeating: "a", count: NameLimit.maximumCharacters)
        let above = String(repeating: "a", count: NameLimit.maximumCharacters + 1)
        XCTAssertEqual(NameLimit.check(below), .accepted(count: NameLimit.maximumCharacters - 1))
        XCTAssertEqual(NameLimit.check(at), .accepted(count: NameLimit.maximumCharacters))
        XCTAssertEqual(NameLimit.check(above), .tooLong(count: NameLimit.maximumCharacters + 1))
        XCTAssertTrue(NameLimit.acceptsNewName(below))
        XCTAssertTrue(NameLimit.acceptsNewName(at))
        XCTAssertFalse(NameLimit.acceptsNewName(above))
    }

    func testWhitespaceIsTrimmedBeforeCountAndSave() {
        let inner = String(repeating: "b", count: NameLimit.maximumCharacters)
        let padded = "  \n\(inner)\t "
        XCTAssertEqual(NameLimit.count(padded), NameLimit.maximumCharacters)
        XCTAssertTrue(NameLimit.acceptsNewName(padded))
        XCTAssertEqual(NameLimit.normalized(padded), inner)
        XCTAssertEqual(NameLimit.check(" \n "), .empty)
        XCTAssertNil(NameLimit.feedback(" \n "))
        XCTAssertEqual(NameLimit.counter("  Cafe  "), "4 / 60")
    }

    func testPastedOverLimitTextIsReportedNotShortened() {
        let pasted = String(repeating: "Street ", count: 12)
        XCTAssertGreaterThan(NameLimit.normalized(pasted).count, NameLimit.maximumCharacters)
        XCTAssertFalse(NameLimit.acceptsNewName(pasted))
        let message = NameLimit.feedback(pasted)
        XCTAssertEqual(message, "Use up to 60 characters. This name has \(NameLimit.normalized(pasted).count).")
        // The policy never returns a clipped value.
        XCTAssertEqual(NameLimit.normalized(pasted).count, pasted.trimmingCharacters(in: .whitespacesAndNewlines).count)
    }

    func testEmojiAndComposedUnicodeCountAsSingleCharacters() {
        let samples = ["👨‍👩‍👧‍👦", "🇯🇵", "👋🏽", "e\u{301}", "🏞️"]
        for sample in samples {
            XCTAssertEqual(sample.count, 1, sample)
            let name = String(repeating: sample, count: NameLimit.maximumCharacters)
            XCTAssertEqual(NameLimit.check(name), .accepted(count: NameLimit.maximumCharacters), sample)
            XCTAssertEqual(NameLimit.check(name + sample),
                           .tooLong(count: NameLimit.maximumCharacters + 1), sample)
        }
        // A naive UTF-16 or Unicode-scalar count would reject these earlier.
        XCTAssertGreaterThan("👨‍👩‍👧‍👦".utf16.count, 1)
    }

    func testUnchangedLegacyNameStaysValidButAReplacementMustMeetTheCap() {
        let legacy = String(repeating: "🏡", count: 100)
        XCTAssertFalse(NameLimit.acceptsNewName(legacy))
        XCTAssertTrue(NameLimit.acceptsSave(legacy, replacing: legacy))
        XCTAssertTrue(NameLimit.acceptsSave("  \(legacy)  ", replacing: legacy))
        XCTAssertFalse(NameLimit.acceptsSave(legacy, replacing: "Short name"))
        XCTAssertFalse(NameLimit.acceptsSave(legacy, replacing: nil))
        XCTAssertFalse(NameLimit.acceptsSave("   ", replacing: legacy))
        XCTAssertTrue(NameLimit.acceptsSave("Short name", replacing: legacy))
    }

    func testBlockingFeedbackStaysQuietForAValidLegacyNameAndBlankText() {
        let legacy = String(repeating: "x", count: NameLimit.maximumCharacters + 10)
        XCTAssertNil(NameLimit.blockingFeedback(legacy, replacing: legacy))
        XCTAssertNil(NameLimit.blockingFeedback(" \n ", replacing: legacy))
        XCTAssertEqual(NameLimit.blockingFeedback(legacy, replacing: nil), NameLimit.feedback(legacy))
        XCTAssertEqual(NameLimit.blockingFeedback(legacy, replacing: "Short"), NameLimit.feedback(legacy))
        XCTAssertNil(NameLimit.blockingFeedback("Short", replacing: legacy))
    }
}
