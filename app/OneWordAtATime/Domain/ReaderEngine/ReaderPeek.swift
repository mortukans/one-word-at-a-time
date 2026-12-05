// ReaderPeek.swift — builds the "hold to peek" passage: the sentence(s) around the word currently
// shown in the reader, with the current group marked for highlighting.
//
// Pure and deterministic (no SwiftUI, no state). Rules:
// - Start at the sentence containing the current group and, when there is room, extend forward to
//   include following sentence(s) until the next one would exceed `maxWords`.
// - If the current sentence alone is longer than `maxWords`, show a window of `maxWords` tokens
//   centred on the current group, with leading/trailing ellipses as needed.
// - Sentence boundaries come from the tokenizer: a token whose `pause == .sentence`, or whose
//   `paragraphEnd` is true, ends a sentence.

struct PeekPassage: Equatable {
    struct Word: Equatable {
        let text: String
        /// True for tokens in the group the reader is currently showing.
        let isCurrent: Bool
        /// A paragraph break follows this word (within the shown window).
        let breakAfter: Bool
    }

    let words: [Word]
    let leadingEllipsis: Bool
    let trailingEllipsis: Bool

    static let empty: PeekPassage = PeekPassage(words: [], leadingEllipsis: false, trailingEllipsis: false)
}

enum ReaderPeek {
    /// `headIndex` is the first token of the visible group; `groupLength` its token count.
    static func passage(tokens: [ReaderToken], headIndex: Int, groupLength: Int, maxWords: Int = 32) -> PeekPassage {
        let count: Int = tokens.count
        guard count > 0, maxWords > 0 else { return PeekPassage.empty }

        let head: Int = min(max(headIndex, 0), count - 1)
        let groupLast: Int = min(max(head + max(groupLength, 1) - 1, head), count - 1)

        let sentenceStart: Int = sentenceStartIndex(tokens: tokens, from: head)
        let sentenceEnd: Int = sentenceEndIndex(tokens: tokens, from: groupLast)

        var start: Int = sentenceStart
        var end: Int = sentenceEnd

        if (end - start + 1) > maxWords {
            // The current sentence is too long: window around the group.
            let window: (Int, Int) = centredWindow(around: head, last: groupLast, count: count, maxWords: maxWords)
            start = window.0
            end = window.1
        } else {
            // Extend forward, whole sentences at a time, while they fit.
            var nextEnd: Int = end
            while nextEnd + 1 < count {
                let followingEnd: Int = sentenceEndIndex(tokens: tokens, from: nextEnd + 1)
                if (followingEnd - start + 1) <= maxWords {
                    nextEnd = followingEnd
                } else {
                    break
                }
            }
            end = nextEnd
        }

        var words: [PeekPassage.Word] = []
        words.reserveCapacity(end - start + 1)
        var index: Int = start
        while index <= end {
            let token: ReaderToken = tokens[index]
            let isCurrent: Bool = index >= head && index <= groupLast
            let breakAfter: Bool = token.paragraphEnd && index < end
            words.append(PeekPassage.Word(text: token.text, isCurrent: isCurrent, breakAfter: breakAfter))
            index += 1
        }

        return PeekPassage(
            words: words,
            leadingEllipsis: start > 0,
            trailingEllipsis: end < count - 1
        )
    }

    // MARK: Private

    /// First token of the sentence that contains `index` (the token after the previous sentence end).
    private static func sentenceStartIndex(tokens: [ReaderToken], from index: Int) -> Int {
        var i: Int = index - 1
        while i >= 0 {
            if tokens[i].pause == .sentence || tokens[i].paragraphEnd {
                return i + 1
            }
            i -= 1
        }
        return 0
    }

    /// Last token of the sentence that contains `index` (inclusive of its terminal punctuation).
    private static func sentenceEndIndex(tokens: [ReaderToken], from index: Int) -> Int {
        let count: Int = tokens.count
        var i: Int = index
        while i < count {
            if tokens[i].pause == .sentence || tokens[i].paragraphEnd {
                return i
            }
            i += 1
        }
        return count - 1
    }

    /// A window of up to `maxWords` tokens that keeps [head...last] visible, biased to show a little
    /// context before the group.
    private static func centredWindow(around head: Int, last: Int, count: Int, maxWords: Int) -> (Int, Int) {
        let groupSpan: Int = last - head + 1
        let slack: Int = max(maxWords - groupSpan, 0)
        let before: Int = slack / 2
        var start: Int = max(head - before, 0)
        var end: Int = min(start + maxWords - 1, count - 1)
        // Pull the start back if we hit the end with room to spare.
        start = max(min(start, end - maxWords + 1), 0)
        if end < last { end = min(last, count - 1) }
        return (start, end)
    }
}
