// ReaderPeekTests.swift — the hold-to-peek passage builder.

import XCTest
@testable import OneWordAtATime

final class ReaderPeekTests: XCTestCase {

    private func token(_ text: String, _ pause: PauseKind = .none, paragraphEnd: Bool = false) -> ReaderToken {
        return ReaderToken(text: text, pause: pause, paragraphEnd: paragraphEnd)
    }

    /// "One two three. Four five six. Seven eight nine."
    private func threeSentences() -> [ReaderToken] {
        return [
            token("One"), token("two"), token("three.", .sentence),
            token("Four"), token("five"), token("six.", .sentence),
            token("Seven"), token("eight"), token("nine.", .sentence, paragraphEnd: true),
        ]
    }

    func testEmptyTokensGiveEmptyPassage() {
        let passage = ReaderPeek.passage(tokens: [], headIndex: 0, groupLength: 1)
        XCTAssertEqual(passage, PeekPassage.empty)
    }

    func testCurrentSentenceOnlyWhenBudgetIsTight() {
        let tokens = threeSentences()
        let passage = ReaderPeek.passage(tokens: tokens, headIndex: 0, groupLength: 1, maxWords: 4)
        XCTAssertEqual(passage.words.map { $0.text }, ["One", "two", "three."])
        XCTAssertTrue(passage.words[0].isCurrent)
        XCTAssertFalse(passage.words[1].isCurrent)
        XCTAssertFalse(passage.leadingEllipsis)
        XCTAssertTrue(passage.trailingEllipsis, "There is more text after this sentence")
    }

    func testExtendsToFollowingSentencesWhenTheyFit() {
        let tokens = threeSentences()
        let passage = ReaderPeek.passage(tokens: tokens, headIndex: 0, groupLength: 1, maxWords: 32)
        XCTAssertEqual(passage.words.count, 9, "All three sentences fit")
        XCTAssertFalse(passage.leadingEllipsis)
        XCTAssertFalse(passage.trailingEllipsis)
        XCTAssertTrue(passage.words[0].isCurrent)
    }

    func testHighlightsTheCurrentGroupInTheMiddle() {
        let tokens = threeSentences()
        // Head at "Four" (index 3), group of 2 words.
        let passage = ReaderPeek.passage(tokens: tokens, headIndex: 3, groupLength: 2, maxWords: 4)
        let currents = passage.words.filter { $0.isCurrent }.map { $0.text }
        XCTAssertEqual(currents, ["Four", "five"])
    }

    func testLongSentenceIsWindowedWithEllipses() {
        var tokens: [ReaderToken] = []
        for index in 0..<40 {
            let isLast = index == 39
            tokens.append(token("w\(index)", isLast ? .sentence : .none, paragraphEnd: isLast))
        }
        let passage = ReaderPeek.passage(tokens: tokens, headIndex: 20, groupLength: 1, maxWords: 10)
        XCTAssertEqual(passage.words.count, 10)
        XCTAssertTrue(passage.leadingEllipsis)
        XCTAssertTrue(passage.trailingEllipsis)
        let currents = passage.words.filter { $0.isCurrent }.map { $0.text }
        XCTAssertEqual(currents, ["w20"], "The current word stays visible inside the window")
    }

    func testHeadIndexIsClamped() {
        let tokens = threeSentences()
        // Out-of-range head must not crash and must still produce a passage.
        let passage = ReaderPeek.passage(tokens: tokens, headIndex: 999, groupLength: 1, maxWords: 8)
        XCTAssertFalse(passage.words.isEmpty)
        XCTAssertTrue(passage.words.contains { $0.isCurrent })
    }
}
