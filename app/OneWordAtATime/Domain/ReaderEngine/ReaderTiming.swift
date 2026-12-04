// ReaderTiming.swift — deterministic display durations for word groups.

enum ReaderTiming {
    static let clausePause: Double = 0.12
    static let sentencePause: Double = 0.25
    static let paragraphPause: Double = 0.38
    static let endOfTextHold: Double = 0.40
    static let minimumGroupDuration: Double = 0.05

    /// k * 60 / wpm, plus (when `punctuationPauses`) the pause earned by the LAST token of the
    /// group only: sentence beats clause, and a paragraph end replaces the punctuation pause when
    /// it is larger. `endOfTextHold` is added when `isLastGroup`, regardless of the pause setting.
    /// The result is never below `minimumGroupDuration`.
    static func duration(for group: ArraySlice<ReaderToken>, wpm: Int, punctuationPauses: Bool, isLastGroup: Bool) -> Double {
        let safeWPM: Int = max(wpm, 1)
        var total: Double = Double(group.count) * 60.0 / Double(safeWPM)

        if punctuationPauses, let last = group.last {
            var extra: Double = 0
            switch last.pause {
            case .none:
                extra = 0
            case .clause:
                extra = clausePause
            case .sentence:
                extra = sentencePause
            }
            if last.paragraphEnd {
                extra = max(extra, paragraphPause)
            }
            total += extra
        }

        if isLastGroup {
            total += endOfTextHold
        }
        return max(total, minimumGroupDuration)
    }

    static func estimatedSeconds(wordCount: Int, wpm: Int) -> Double {
        let safeWPM: Int = max(wpm, 1)
        let safeCount: Int = max(wordCount, 0)
        return Double(safeCount) * 60.0 / Double(safeWPM)
    }

    /// "under 1 min", "1 min", "4 min". Minutes are rounded to the nearest whole minute.
    static func readingTimeLabel(wordCount: Int, wpm: Int) -> String {
        let seconds: Double = estimatedSeconds(wordCount: wordCount, wpm: wpm)
        if seconds < 60 {
            return "under 1 min"
        }
        let minutes: Int = max(1, Int((seconds / 60.0).rounded()))
        return "\(minutes) min"
    }
}
