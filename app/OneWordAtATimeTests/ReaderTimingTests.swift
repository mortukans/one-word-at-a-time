import XCTest
@testable import OneWordAtATime

final class ReaderTimingTests: XCTestCase {

    private let accuracy: Double = 1e-9

    private func token(_ text: String, _ pause: PauseKind = .none, paragraphEnd: Bool = false) -> ReaderToken {
        return ReaderToken(text: text, pause: pause, paragraphEnd: paragraphEnd)
    }

    private func slice(_ tokens: [ReaderToken]) -> ArraySlice<ReaderToken> {
        return ArraySlice<ReaderToken>(tokens)
    }

    private func duration(_ tokens: [ReaderToken], wpm: Int = 300, pauses: Bool = true, last: Bool = false) -> Double {
        return ReaderTiming.duration(for: slice(tokens), wpm: wpm, punctuationPauses: pauses, isLastGroup: last)
    }

    // MARK: Base formula

    func testSingleWordBaseDuration() {
        XCTAssertEqual(duration([token("a")], wpm: 300), 0.2, accuracy: accuracy)
        XCTAssertEqual(duration([token("a")], wpm: 250), 0.24, accuracy: accuracy)
    }

    func testGroupDurationScalesWithWordCount() {
        let three = [token("a"), token("b"), token("c")]
        XCTAssertEqual(duration(three, wpm: 300), 0.6, accuracy: accuracy)
        let five = [token("a"), token("b"), token("c"), token("d"), token("e")]
        XCTAssertEqual(duration(five, wpm: 600), 0.5, accuracy: accuracy)
    }

    // MARK: Punctuation pauses

    func testClausePauseIsAddedForLastToken() {
        XCTAssertEqual(duration([token("a,", .clause)]), 0.2 + ReaderTiming.clausePause, accuracy: accuracy)
    }

    func testSentencePauseIsAddedForLastToken() {
        XCTAssertEqual(duration([token("a.", .sentence)]), 0.2 + ReaderTiming.sentencePause, accuracy: accuracy)
    }

    func testParagraphPauseIsAddedForParagraphEnd() {
        XCTAssertEqual(duration([token("a", .none, paragraphEnd: true)]), 0.2 + ReaderTiming.paragraphPause, accuracy: accuracy)
    }

    func testParagraphPauseReplacesSentencePauseRatherThanStacking() {
        XCTAssertEqual(duration([token("a.", .sentence, paragraphEnd: true)]), 0.2 + ReaderTiming.paragraphPause, accuracy: accuracy)
    }

    func testPunctuationOnEarlierTokensIsIgnored() {
        let group = [token("a.", .sentence, paragraphEnd: true), token("b,", .clause), token("c")]
        XCTAssertEqual(duration(group), 0.6, accuracy: accuracy)
    }

    func testPausesAreSkippedWhenDisabled() {
        XCTAssertEqual(duration([token("a.", .sentence, paragraphEnd: true)], pauses: false), 0.2, accuracy: accuracy)
    }

    // MARK: End of text

    func testEndOfTextHoldIsAdded() {
        XCTAssertEqual(duration([token("a")], last: true), 0.2 + ReaderTiming.endOfTextHold, accuracy: accuracy)
    }

    func testEndOfTextHoldIsAddedEvenWithPausesDisabled() {
        XCTAssertEqual(duration([token("a.", .sentence)], pauses: false, last: true), 0.2 + ReaderTiming.endOfTextHold, accuracy: accuracy)
    }

    func testEndOfTextHoldStacksWithPunctuationPause() {
        let expected: Double = 0.2 + ReaderTiming.paragraphPause + ReaderTiming.endOfTextHold
        XCTAssertEqual(duration([token("a.", .sentence, paragraphEnd: true)], last: true), expected, accuracy: accuracy)
    }

    // MARK: Clamp and determinism

    func testEmptyGroupIsClampedToMinimum() {
        XCTAssertEqual(duration([]), ReaderTiming.minimumGroupDuration, accuracy: accuracy)
    }

    func testDurationsAreAlwaysPositiveAcrossTheWholeRange() {
        let tokens = [token("a"), token("b,", .clause), token("c."), token("d"), token("e")]
        var wpm: Int = ReaderLimits.wpmRange.lowerBound
        while wpm <= ReaderLimits.wpmRange.upperBound {
            for size in 1...5 {
                for pauses in [true, false] {
                    let value = ReaderTiming.duration(for: tokens[0..<size], wpm: wpm, punctuationPauses: pauses, isLastGroup: false)
                    XCTAssertGreaterThanOrEqual(value, ReaderTiming.minimumGroupDuration)
                    XCTAssertTrue(value.isFinite)
                }
            }
            wpm += ReaderLimits.wpmStep
        }
    }

    func testZeroOrNegativeWPMDoesNotProduceInfiniteDuration() {
        XCTAssertTrue(duration([token("a")], wpm: 0).isFinite)
        XCTAssertTrue(duration([token("a")], wpm: -50).isFinite)
        XCTAssertGreaterThan(duration([token("a")], wpm: 0), 0)
    }

    func testDurationIsDeterministic() {
        let group = [token("a,", .clause), token("b.", .sentence, paragraphEnd: true)]
        XCTAssertEqual(duration(group, wpm: 425, last: true), duration(group, wpm: 425, last: true))
    }

    func testFastestSpeedStaysAboveMinimum() {
        XCTAssertEqual(duration([token("a")], wpm: 900), 60.0 / 900.0, accuracy: accuracy)
    }

    // MARK: Estimates

    func testEstimatedSeconds() {
        XCTAssertEqual(ReaderTiming.estimatedSeconds(wordCount: 250, wpm: 250), 60, accuracy: accuracy)
        XCTAssertEqual(ReaderTiming.estimatedSeconds(wordCount: 0, wpm: 250), 0, accuracy: accuracy)
        XCTAssertEqual(ReaderTiming.estimatedSeconds(wordCount: 900, wpm: 300), 180, accuracy: accuracy)
    }

    func testReadingTimeLabelUnderOneMinute() {
        XCTAssertEqual(ReaderTiming.readingTimeLabel(wordCount: 0, wpm: 250), "under 1 min")
        XCTAssertEqual(ReaderTiming.readingTimeLabel(wordCount: 100, wpm: 250), "under 1 min")
    }

    func testReadingTimeLabelOneMinute() {
        XCTAssertEqual(ReaderTiming.readingTimeLabel(wordCount: 250, wpm: 250), "1 min")
        XCTAssertEqual(ReaderTiming.readingTimeLabel(wordCount: 300, wpm: 250), "1 min")
    }

    func testReadingTimeLabelSeveralMinutes() {
        XCTAssertEqual(ReaderTiming.readingTimeLabel(wordCount: 1000, wpm: 250), "4 min")
        XCTAssertEqual(ReaderTiming.readingTimeLabel(wordCount: 500, wpm: 250), "2 min")
    }
}
