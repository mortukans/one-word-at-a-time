// Tokenizer.swift — turns a source text into lexical reading tokens.
//
// v1 rules (documented limits):
// - Tokens are split on Unicode whitespace and newlines. Languages written without spaces
//   (Chinese, Japanese, Thai) therefore produce one token per whitespace-delimited run.
// - Punctuation, apostrophes, quotes, accents, emoji and em-dashes stay attached to their word.
// - A token made only of punctuation ("—", "-", "...", "* * *") is glued onto the previous token
//   without a space, unless a paragraph break separates them or there is no previous token.
// - "&", "@", "#" and "%" are treated as words when they stand alone.
// - Iteration is by `Character` (grapheme cluster), so "\r\n" is one newline and emoji sequences
//   or combining accents are never split.

enum PauseKind: Equatable {
    case none
    case clause
    case sentence
}

struct ReaderToken: Equatable {
    /// Lexical word with attached punctuation. Never empty, never contains whitespace.
    let text: String
    /// Derived from trailing punctuation, looking through closing quotes and brackets.
    let pause: PauseKind
    /// True when a blank line (2+ newlines) or the end of the text follows this token.
    let paragraphEnd: Bool
}

enum Tokenizer {

    // MARK: Public

    static func tokenize(_ text: String) -> [ReaderToken] {
        var texts: [String] = []
        var paragraphEnds: [Bool] = []

        var current: String = ""
        var currentIsPunctuationOnly: Bool = true
        var gapNewlines: Int = 0

        for character in text {
            if isSeparator(character) {
                if !current.isEmpty {
                    commit(word: current,
                           punctuationOnly: currentIsPunctuationOnly,
                           breakBefore: gapNewlines >= 2,
                           texts: &texts,
                           paragraphEnds: &paragraphEnds)
                    current = ""
                    currentIsPunctuationOnly = true
                    gapNewlines = 0
                }
                if character.isNewline {
                    gapNewlines += 1
                }
            } else {
                current.append(character)
                if !isMergeablePunctuation(character) {
                    currentIsPunctuationOnly = false
                }
            }
        }
        if !current.isEmpty {
            commit(word: current,
                   punctuationOnly: currentIsPunctuationOnly,
                   breakBefore: gapNewlines >= 2,
                   texts: &texts,
                   paragraphEnds: &paragraphEnds)
        }

        if !paragraphEnds.isEmpty {
            paragraphEnds[paragraphEnds.count - 1] = true
        }

        var tokens: [ReaderToken] = []
        tokens.reserveCapacity(texts.count)
        var index: Int = 0
        while index < texts.count {
            let word: String = texts[index]
            tokens.append(ReaderToken(text: word,
                                      pause: pauseKind(for: word),
                                      paragraphEnd: paragraphEnds[index]))
            index += 1
        }
        return tokens
    }

    /// Same result as `tokenize(text).count`, without building any strings.
    static func wordCount(_ text: String) -> Int {
        var count: Int = 0
        var inWord: Bool = false
        var wordIsPunctuationOnly: Bool = true
        var gapNewlines: Int = 0

        for character in text {
            if isSeparator(character) {
                if inWord {
                    let merges: Bool = wordIsPunctuationOnly && count > 0 && gapNewlines < 2
                    if !merges {
                        count += 1
                    }
                    inWord = false
                    wordIsPunctuationOnly = true
                    gapNewlines = 0
                }
                if character.isNewline {
                    gapNewlines += 1
                }
            } else {
                inWord = true
                if !isMergeablePunctuation(character) {
                    wordIsPunctuationOnly = false
                }
            }
        }
        if inWord {
            let merges: Bool = wordIsPunctuationOnly && count > 0 && gapNewlines < 2
            if !merges {
                count += 1
            }
        }
        return count
    }

    /// Pause implied by the trailing punctuation of a single token.
    static func pauseKind(for word: String) -> PauseKind {
        for character in word.reversed() {
            if closingMarks.contains(character) {
                continue
            }
            if sentenceMarks.contains(character) {
                return .sentence
            }
            if clauseMarks.contains(character) {
                return .clause
            }
            return .none
        }
        // The token was made only of closing marks (or was empty).
        return .none
    }

    // MARK: Private

    private static let zeroWidthSpace: Character = "\u{200B}"
    private static let byteOrderMark: Character = "\u{FEFF}"

    /// Closing quotes and brackets that may sit after the real terminal punctuation.
    private static let closingMarks: Set<Character> = [
        "\"", "'", "\u{201D}", "\u{2019}", "\u{00BB}", "\u{203A}",
        ")", "]", "}", "\u{300D}", "\u{300F}"
    ]

    private static let sentenceMarks: Set<Character> = [
        ".", "?", "!", "\u{2026}", "\u{203D}", "\u{3002}", "\u{FF01}", "\u{FF1F}"
    ]

    private static let clauseMarks: Set<Character> = [
        ",", ";", ":", "\u{3001}", "\u{FF0C}", "\u{FF1B}", "\u{FF1A}"
    ]

    /// Punctuation characters that still read as a word when they stand alone.
    private static let standaloneSymbols: Set<Character> = ["&", "@", "#", "%"]

    private static func isSeparator(_ character: Character) -> Bool {
        if character.isWhitespace { return true }
        if character == zeroWidthSpace { return true }
        if character == byteOrderMark { return true }
        return false
    }

    private static func isMergeablePunctuation(_ character: Character) -> Bool {
        if standaloneSymbols.contains(character) { return false }
        return character.isPunctuation
    }

    private static func commit(word: String,
                               punctuationOnly: Bool,
                               breakBefore: Bool,
                               texts: inout [String],
                               paragraphEnds: inout [Bool]) {
        let lastIndex: Int = texts.count - 1
        if breakBefore && lastIndex >= 0 {
            paragraphEnds[lastIndex] = true
        }
        if punctuationOnly && lastIndex >= 0 && !breakBefore {
            texts[lastIndex].append(contentsOf: word)
        } else {
            texts.append(word)
            paragraphEnds.append(false)
        }
    }
}
