// Tokenizer.swift — turns a source text into lexical reading tokens.
//
// Rules:
// - Tokens are split on Unicode whitespace and newlines. Runs in scripts written without spaces
//   (Chinese, Japanese, Thai, …) are then cut into words with NLTokenizer.
// - Nothing longer than `maxTokenCharacters` reaches the reader, where it would run off the
//   screen: web addresses are cut after "/", "-", "." and the like, other runs at the limit.
// - Punctuation, apostrophes, quotes, accents, emoji and em-dashes stay attached to their word.
// - A token made only of punctuation ("—", "-", "...", "* * *") is glued onto the previous token
//   without a space, unless a paragraph break separates them or there is no previous token.
// - "&", "@", "#" and "%" are treated as words when they stand alone.
// - Iteration is by `Character` (grapheme cluster), so "\r\n" is one newline and emoji sequences
//   or combining accents are never split.

import NaturalLanguage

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
            let words: [String] = isUnspaced(texts[index]) ? unspacedWords(texts[index]) : [texts[index]]
            for (wordIndex, word) in words.enumerated() {
                let pieces: [String] = readablePieces(word)
                for (pieceIndex, piece) in pieces.enumerated() {
                    // A cut inside a word or an address is not the end of a sentence.
                    let endsWord: Bool = pieceIndex == pieces.count - 1
                    tokens.append(ReaderToken(text: piece,
                                              pause: endsWord ? pauseKind(for: piece) : PauseKind.none,
                                              paragraphEnd: endsWord && wordIndex == words.count - 1 && paragraphEnds[index]))
                }
            }
            index += 1
        }
        return tokens
    }

    /// The number of reading steps in `text`: always `tokenize(text).count`.
    static func wordCount(_ text: String) -> Int {
        return tokenize(text).count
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
        // A divider ("----------------") says no more than its first few characters.
        let isDivider: Bool = punctuationOnly && word.count > maxTokenCharacters
        let shown: String = isDivider ? String(word.prefix(3)) : word
        if punctuationOnly && lastIndex >= 0 && !breakBefore {
            // A few marks at most: "* * * * * *" must not grow an endless tail on the word.
            let tail: Int = texts[lastIndex].reversed().prefix(while: { isMergeablePunctuation($0) }).count
            if tail + shown.count <= maxMergedPunctuation {
                texts[lastIndex].append(contentsOf: shown)
            }
        } else {
            texts.append(shown)
            paragraphEnds.append(false)
        }
    }

    // MARK: Runs that do not fit on the screen

    /// Longest token shown at once. Real words stay whole (German and Latvian reach the high
    /// twenties); `PivotFit` can shrink this many characters onto the narrowest iPhone.
    static let maxTokenCharacters: Int = 30

    private static let maxMergedPunctuation: Int = 8

    private static let breakAfter: Set<Character> = [
        "/", "-", ".", "_", "?", "&", "=", ",", ";", ":", "\u{2013}", "\u{2014}", "\u{2026}"
    ]

    /// Opening marks belong to the word that follows them.
    private static let openingMarks: Set<Character> = [
        "(", "[", "{", "\u{201C}", "\u{2018}", "\u{00AB}", "\u{300C}", "\u{300E}", "\u{300A}",
        "\u{3010}", "\u{FF08}"
    ]

    /// Contains a script that is written without spaces between words.
    private static func isUnspaced(_ text: String) -> Bool {
        return text.unicodeScalars.contains { (scalar: Unicode.Scalar) -> Bool in
            switch scalar.value {
            case 0x0E00...0x0EFF,       // Thai, Lao
                 0x1000...0x109F,       // Myanmar
                 0x1780...0x17FF,       // Khmer
                 0x3040...0x30FF,       // Hiragana, Katakana
                 0x3400...0x4DBF, 0x4E00...0x9FFF, 0xF900...0xFAFF, 0x20000...0x3FFFF: // Han
                return true
            default:
                return false
            }
        }
    }

    /// The words of an unspaced run, punctuation attached. Joined, they are the run again.
    private static func unspacedWords(_ run: String) -> [String] {
        let tokenizer: NLTokenizer = NLTokenizer(unit: .word)
        tokenizer.string = run
        var starts: [String.Index] = []
        for range in tokenizer.tokens(for: run.startIndex..<run.endIndex) {
            var start: String.Index = range.lowerBound
            while start > (starts.last ?? run.startIndex) {
                let before: String.Index = run.index(before: start)
                guard before > (starts.last ?? run.startIndex) || starts.isEmpty,
                      openingMarks.contains(run[before]) else { break }
                start = before
            }
            starts.append(start)
        }
        guard starts.count > 1 else { return [run] }
        starts[0] = run.startIndex
        var words: [String] = []
        for (index, start) in starts.enumerated() {
            let end: String.Index = index + 1 < starts.count ? starts[index + 1] : run.endIndex
            if start < end {
                words.append(String(run[start..<end]))
            }
        }
        return words
    }

    /// `word` itself, or pieces of at most `maxTokenCharacters` when it is longer.
    private static func readablePieces(_ word: String) -> [String] {
        var rest: [Character] = Array(word)
        guard rest.count > maxTokenCharacters else { return [word] }
        var pieces: [String] = []
        while rest.count > maxTokenCharacters {
            var cut: Int = maxTokenCharacters
            // Prefer a natural break, but not one that leaves a tiny first piece.
            if let natural: Int = (8..<maxTokenCharacters).last(where: { (offset: Int) -> Bool in
                return breakAfter.contains(rest[offset]) && !breakAfter.contains(rest[offset + 1])
            }) {
                cut = natural + 1
            }
            pieces.append(String(rest[0..<cut]))
            rest.removeFirst(cut)
        }
        pieces.append(String(rest))
        return pieces
    }
}
