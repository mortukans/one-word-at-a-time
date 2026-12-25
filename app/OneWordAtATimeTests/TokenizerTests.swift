import XCTest
@testable import OneWordAtATime

final class TokenizerTests: XCTestCase {

    private func texts(_ source: String) -> [String] {
        return Tokenizer.tokenize(source).map { $0.text }
    }

    // MARK: Splitting

    func testEmptyStringHasNoTokens() {
        XCTAssertEqual(Tokenizer.tokenize("").count, 0)
        XCTAssertEqual(Tokenizer.wordCount(""), 0)
    }

    func testWhitespaceOnlyHasNoTokens() {
        XCTAssertEqual(Tokenizer.tokenize("  \n\t \r\n  ").count, 0)
        XCTAssertEqual(Tokenizer.wordCount("  \n\t \r\n  "), 0)
    }

    func testSplitsOnSingleSpaces() {
        XCTAssertEqual(texts("one two three"), ["one", "two", "three"])
    }

    func testMultipleSpacesTabsAndNewlinesProduceNoEmptyTokens() {
        let tokens = Tokenizer.tokenize("  one   two\t\tthree \n\n\n four\n")
        XCTAssertEqual(tokens.map { $0.text }, ["one", "two", "three", "four"])
        for token in tokens {
            XCTAssertFalse(token.text.isEmpty)
            XCTAssertFalse(token.text.contains(where: { $0.isWhitespace }))
        }
    }

    func testCRLFIsTreatedAsNewline() {
        let tokens = Tokenizer.tokenize("alpha\r\nbeta\r\n\r\ngamma")
        XCTAssertEqual(tokens.map { $0.text }, ["alpha", "beta", "gamma"])
        XCTAssertEqual(tokens.map { $0.paragraphEnd }, [false, true, true])
    }

    func testNonBreakingSpaceSeparatesWords() {
        XCTAssertEqual(texts("a\u{00A0}b"), ["a", "b"])
    }

    func testZeroWidthSpaceAndByteOrderMarkAreSeparators() {
        XCTAssertEqual(texts("\u{FEFF}first\u{200B}second"), ["first", "second"])
    }

    // MARK: Unicode

    func testStraightApostrophesStayInsideWords() {
        XCTAssertEqual(texts("don't it's 'tis"), ["don't", "it's", "'tis"])
    }

    func testCurlyApostrophesStayInsideWords() {
        XCTAssertEqual(texts("don\u{2019}t it\u{2019}s"), ["don\u{2019}t", "it\u{2019}s"])
    }

    func testCurlyQuotesStayAttached() {
        let tokens = Tokenizer.tokenize("\u{201C}Hello,\u{201D} she said.")
        XCTAssertEqual(tokens.map { $0.text }, ["\u{201C}Hello,\u{201D}", "she", "said."])
        XCTAssertEqual(tokens.map { $0.pause }, [.clause, .none, .sentence])
    }

    func testAccentedWordsAreKeptWhole() {
        XCTAssertEqual(texts("na\u{00EF}ve caf\u{00E9} \u{0101}bols"), ["na\u{00EF}ve", "caf\u{00E9}", "\u{0101}bols"])
    }

    func testCombiningAccentIsNotSplit() {
        let tokens = Tokenizer.tokenize("cafe\u{0301} au lait")
        XCTAssertEqual(tokens.count, 3)
        XCTAssertEqual(tokens[0].text, "cafe\u{0301}")
        XCTAssertEqual(tokens[0].text.count, 4)
    }

    func testEmojiAreTokens() {
        let thumbs = "\u{1F44D}\u{1F3FD}"
        let family = "\u{1F468}\u{200D}\u{1F469}\u{200D}\u{1F467}"
        XCTAssertEqual(texts("I \(thumbs) it \(family)"), ["I", thumbs, "it", family])
    }

    func testEmojiAttachedToWordStaysAttached() {
        XCTAssertEqual(texts("great\u{1F389}! yes"), ["great\u{1F389}!", "yes"])
    }

    func testEmDashInsideWordStaysAttached() {
        XCTAssertEqual(texts("well\u{2014}maybe not"), ["well\u{2014}maybe", "not"])
    }

    // MARK: Punctuation-only tokens

    func testLoneEmDashMergesOntoPreviousWordWithoutSpace() {
        XCTAssertEqual(texts("word \u{2014} next"), ["word\u{2014}", "next"])
    }

    func testLoneHyphenMergesOntoPreviousWord() {
        XCTAssertEqual(texts("left - right"), ["left-", "right"])
    }

    func testLoneEllipsisMergesAndGivesSentencePause() {
        let tokens = Tokenizer.tokenize("wait ... what")
        XCTAssertEqual(tokens.map { $0.text }, ["wait...", "what"])
        XCTAssertEqual(tokens[0].pause, .sentence)
    }

    func testLeadingDashWithNoPreviousTokenIsKept() {
        let tokens = Tokenizer.tokenize("- start")
        XCTAssertEqual(tokens.map { $0.text }, ["-", "start"])
        XCTAssertEqual(tokens[0].pause, PauseKind.none)
    }

    func testOnlyDashesIsOneToken() {
        XCTAssertEqual(texts("\u{2014} \u{2014} \u{2014}"), ["\u{2014}\u{2014}\u{2014}"])
    }

    func testDashAfterParagraphBreakIsNotMergedAcrossTheBreak() {
        let tokens = Tokenizer.tokenize("The end.\n\n\u{2014} Author")
        XCTAssertEqual(tokens.map { $0.text }, ["The", "end.", "\u{2014}", "Author"])
        XCTAssertEqual(tokens.map { $0.paragraphEnd }, [false, true, false, true])
    }

    func testStandaloneAmpersandIsAWord() {
        XCTAssertEqual(texts("salt & pepper"), ["salt", "&", "pepper"])
    }

    // MARK: Pauses

    func testClausePauseMarks() {
        XCTAssertEqual(Tokenizer.tokenize("one, two; three: four").map { $0.pause },
                       [.clause, .clause, .clause, .none])
    }

    func testSentencePauseMarks() {
        XCTAssertEqual(Tokenizer.tokenize("One. Two? Three! Four\u{2026} five").map { $0.pause },
                       [.sentence, .sentence, .sentence, .sentence, .none])
    }

    func testPauseLooksThroughClosingQuotesAndBrackets() {
        XCTAssertEqual(Tokenizer.pauseKind(for: "(really?)"), .sentence)
        XCTAssertEqual(Tokenizer.pauseKind(for: "end.\""), .sentence)
        XCTAssertEqual(Tokenizer.pauseKind(for: "stop!\u{201D})"), .sentence)
        XCTAssertEqual(Tokenizer.pauseKind(for: "[first,]"), .clause)
        XCTAssertEqual(Tokenizer.pauseKind(for: "(plain)"), PauseKind.none)
    }

    func testPunctuationInsideWordGivesNoPause() {
        XCTAssertEqual(Tokenizer.pauseKind(for: "3.14"), PauseKind.none)
        XCTAssertEqual(Tokenizer.pauseKind(for: "e.g"), PauseKind.none)
    }

    // MARK: Paragraphs

    func testParagraphEndFlags() {
        let tokens = Tokenizer.tokenize("One two.\n\nThree four.\nFive.")
        XCTAssertEqual(tokens.map { $0.text }, ["One", "two.", "Three", "four.", "Five."])
        XCTAssertEqual(tokens.map { $0.paragraphEnd }, [false, true, false, false, true])
    }

    func testBlankLineContainingSpacesIsAParagraphBreak() {
        let tokens = Tokenizer.tokenize("a\n   \n b")
        XCTAssertEqual(tokens.map { $0.paragraphEnd }, [true, true])
    }

    func testSingleNewlineIsNotAParagraphBreak() {
        let tokens = Tokenizer.tokenize("line one\nline two")
        XCTAssertEqual(tokens.map { $0.paragraphEnd }, [false, false, false, true])
    }

    func testLastTokenIsAlwaysParagraphEnd() {
        let tokens = Tokenizer.tokenize("just one sentence")
        XCTAssertEqual(tokens.last?.paragraphEnd, true)
    }

    // MARK: Runs that would not fit on the screen

    func testChineseAndJapaneseAreCutIntoWordsWithNothingLost() {
        let samples: [String] = [
            "今天天气很好，我们一起去公园散步吧。",
            "吾輩は猫である。名前はまだ無い。どこで生れたかとんと見当がつかぬ。"
        ]
        for sample in samples {
            let tokens = Tokenizer.tokenize(sample)
            XCTAssertGreaterThan(tokens.count, 5, sample)
            XCTAssertEqual(tokens.map { $0.text }.joined(), sample)
            XCTAssertLessThanOrEqual(tokens.map { $0.text.count }.max() ?? 0, 8, sample)
            XCTAssertEqual(tokens.last?.pause, .sentence)
            XCTAssertEqual(tokens.filter { $0.paragraphEnd }.count, 1)
            XCTAssertEqual(tokens.last?.paragraphEnd, true)
        }
        XCTAssertTrue(Tokenizer.tokenize(samples[0]).contains { $0.text.hasSuffix("，") && $0.pause == .clause })
    }

    func testThaiIsCutIntoWords() {
        let sample = "วันนี้อากาศดีมากเราไปเดินเล่นที่สวนกันเถอะ"
        let tokens = Tokenizer.tokenize(sample)
        XCTAssertGreaterThan(tokens.count, 3)
        XCTAssertEqual(tokens.map { $0.text }.joined(), sample)
    }

    func testSpacedScriptsAreLeftAlone() {
        XCTAssertEqual(texts("안녕하세요 세계 مرحبا بالعالم שלום"), ["안녕하세요", "세계", "مرحبا", "بالعالم", "שלום"])
    }

    func testLongRealWordsStayWhole() {
        XCTAssertEqual(texts("pretpulksteņrādītājvirziens internationalization"),
                       ["pretpulksteņrādītājvirziens", "internationalization"])
    }

    func testWebAddressIsCutAtNaturalBreaks() {
        let address = "https://example.com/articles/2026/12/a-very-long-address-that-never-ends?page=2"
        let tokens = Tokenizer.tokenize("See \(address) now.")
        XCTAssertEqual(tokens.first?.text, "See")
        XCTAssertEqual(tokens.last?.text, "now.")
        let pieces = tokens.dropFirst().dropLast()
        XCTAssertEqual(pieces.map { $0.text }.joined(), address)
        XCTAssertEqual(pieces.first?.text, "https://example.com/articles/")
        XCTAssertTrue(pieces.allSatisfy { $0.pause == .none })
    }

    func testEndlessRunNeverExceedsTheLimit() {
        let run = String(repeating: "x", count: 20_000)
        let tokens = Tokenizer.tokenize(run)
        XCTAssertEqual(tokens.map { $0.text }.joined(), run)
        XCTAssertLessThanOrEqual(tokens.map { $0.text.count }.max() ?? 0, Tokenizer.maxTokenCharacters)
        XCTAssertEqual(tokens.filter { $0.paragraphEnd }.count, 1)
    }

    func testDividersDoNotFloodTheScreen() {
        let line = String(repeating: "-", count: 80)
        XCTAssertEqual(texts("end. \(line) next"), ["end.---", "next"])
        XCTAssertEqual(texts("end.\n\n\(line)\n\nnext"), ["end.", "---", "next"])
        let stars = Tokenizer.tokenize("end" + String(repeating: " *", count: 60) + " next")
        XCTAssertEqual(stars.map { $0.text }, ["end********", "next"])
    }

    // MARK: Nothing lost, doubled or reordered

    /// xorshift: the same "random" texts on every run.
    private struct Dice: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state ^= state << 13
            state ^= state >> 7
            state ^= state << 17
            return state
        }
    }

    private static let runs: [String] = [
        "a", "word", "pretpulksteņrādītājvirziens", "cafe\u{0301}", "ķ\u{0327}", "Straße", "don’t", "3.14", "&", "#tag",
        "https://example.com/a-b/", "?q=1&r=2", "_", "/", "今天天气很好", "我们", "，", "。", "「猫」", "（注）",
        "吾輩は猫である", "カタカナ", "か\u{3099}", "안녕하세요", "วันนี้อากาศดีมาก", "ที่", "ພາສາລາວ", "မြန်မာ", "ភាសាខ្មែរ",
        "مرحبا", "بِالْعَالَمِ", "שָׁלוֹם", "नमस्ते", "👍🏽", "👨‍👩‍👧", "🇱🇻", "❤️", "𠮷", "x\u{200D}y", "“", "”", "(", ")", "—", "-", "…", "!", "\""
    ]

    private static func randomText(_ dice: inout Dice) -> String {
        var text: String = ""
        for _ in 0..<Int.random(in: 1...60, using: &dice) {
            // Long rows of marks are shortened on purpose (testDividersDoNotFloodTheScreen).
            let marks: Int = text.filter { !$0.isWhitespace }.reversed().prefix(while: { $0.isPunctuation }).count
            text += marks < 5 ? runs.randomElement(using: &dice)! : "word"
            switch Int.random(in: 0..<12, using: &dice) {
            case 0, 1, 2: text += " "
            case 3: text += "\n"
            case 4: text += "\r\n\r\n"
            default: break
            }
        }
        return text
    }

    private static func scalars(_ text: String) -> [Unicode.Scalar] {
        return text.unicodeScalars.filter { !$0.properties.isWhitespace }
    }

    func testPiecesOfRandomTextsJoinToTheSameText() {
        var dice: Dice = Dice(state: 20_261_225)
        for round in 0..<3_000 {
            let text: String = Self.randomText(&dice)
            let tokens: [ReaderToken] = Tokenizer.tokenize(text)
            let joined: String = tokens.map { $0.text }.joined()
            guard Self.scalars(joined) == Self.scalars(text) else {
                return XCTFail("round \(round): \(text.debugDescription) came out as \(joined.debugDescription)")
            }
            let letters: Int = text.filter { !$0.isWhitespace }.count
            let shown: Int = tokens.reduce(0) { $0 + $1.text.count }
            XCTAssertEqual(shown, letters, "a letter was cut in two: \(text.debugDescription)")
            XCTAssertTrue(tokens.allSatisfy { !$0.text.isEmpty && $0.text.count <= Tokenizer.maxTokenCharacters + 8 }, text)
        }
    }

    func testLargestTextsAreCutQuickly() {
        let limit: Int = ReaderLimits.maxTextCharacters
        let samples: [(name: String, text: String)] = [
            ("english", String(repeating: "The quick brown fox. ", count: limit / 21)),
            ("chinese", String(repeating: "今天天气很好，我们去公园。", count: limit / 13)),
            ("chinese, one letter at a time", String(repeating: "猫 ", count: limit / 2)),
            ("chinese, two letters at a time", String(repeating: "今天 ", count: limit / 3)),
            ("thai", String(repeating: "วันนี้อากาศดีมาก", count: limit / 12)),
            ("one run", String(repeating: "x", count: limit))
        ]
        for sample in samples {
            let start: Double = ProcessInfo.processInfo.systemUptime
            let count: Int = Tokenizer.wordCount(sample.text)
            let seconds: Double = ProcessInfo.processInfo.systemUptime - start
            print("TIMING \(sample.name): \(count) steps, \(seconds) s")
            XCTAssertLessThan(seconds, 2, sample.name)
        }
        // A whole book in the editor: everything one redraw asks of the model.
        var model: TextEditorModel = TextEditorModel()
        model.applyPaste(String(repeating: "Vecais zvejnieks lēni gāja gar jūru. ", count: 27_000))
        let start: Double = ProcessInfo.processInfo.systemUptime
        _ = (model.canSave, model.helperMessage, model.helperIsError, model.isNearLimit, model.counterLabel, model.counterFraction)
        print("TIMING book in the editor: \(ProcessInfo.processInfo.systemUptime - start) s")
        XCTAssertFalse(model.canSave)
    }

    // MARK: wordCount

    func testWordCountMatchesTokenizeCount() {
        let samples: [String] = [
            "",
            "   ",
            "one",
            "one two three",
            "word \u{2014} next",
            "- start",
            "wait ... what",
            "The end.\n\n\u{2014} Author",
            "\u{2014} \u{2014} \u{2014}",
            "a\r\nb\r\n\r\nc",
            "salt & pepper",
            "I \u{1F44D}\u{1F3FD} it",
            "trailing dash \u{2014}",
            "\n\n- \n\n- x",
            "\u{FEFF}first\u{200B}second",
            "今天天气很好。 ok"
        ]
        for sample in samples {
            XCTAssertEqual(Tokenizer.wordCount(sample), Tokenizer.tokenize(sample).count, "sample: \(sample)")
        }
    }

    func testTwentyThousandCharacterText() {
        var source: String = ""
        var expected: Int = 0
        var length: Int = 0
        while length < 19_990 {
            let piece: String = "word\(expected % 10), "
            source += piece
            length += piece.count
            expected += 1
        }
        XCTAssertEqual(source.count, length)
        XCTAssertLessThanOrEqual(source.count, 20_000)
        let tokens = Tokenizer.tokenize(source)
        XCTAssertEqual(tokens.count, expected)
        XCTAssertEqual(Tokenizer.wordCount(source), expected)
        XCTAssertEqual(tokens.first?.text, "word0,")
        XCTAssertEqual(tokens.filter { $0.text.isEmpty }.count, 0)
    }
}
