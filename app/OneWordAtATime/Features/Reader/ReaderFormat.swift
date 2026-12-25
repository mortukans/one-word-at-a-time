// ReaderFormat.swift — the reader's strings and the one piece of shared geometry. Pure helpers.

import SwiftUI

enum ReaderFormat {
    /// "250 WPM"
    static func wpmShort(_ wpm: Int) -> String {
        return "\(wpm) WPM"
    }

    /// "250 words per minute"
    static func wpmSpoken(_ wpm: Int) -> String {
        return "\(wpm) words per minute"
    }

    /// "1 word" / "3 words"
    static func wordsShort(_ count: Int) -> String {
        return count == 1 ? "1 word" : "\(count) words"
    }

    /// "1 word on screen" / "3 words on screen"
    static func wordsSpoken(_ count: Int) -> String {
        return count == 1 ? "1 word on screen" : "\(count) words on screen"
    }

    /// 0...100, rounded.
    static func percent(_ progress: Double) -> Int {
        let safe: Double = progress.isNaN ? 0 : progress
        let clamped: Double = min(max(safe, 0), 1)
        return Int((clamped * 100).rounded())
    }

    /// "42 / 310 words · 14%"
    static func status(completed: Int, total: Int, progress: Double, unit: String = "words") -> String {
        return "\(completed) / \(total) \(unit) · \(percent(progress))%"
    }

    /// "42 of 310 words, 14 percent"
    static func statusSpoken(completed: Int, total: Int, progress: Double) -> String {
        return "\(completed) of \(total) words, \(percent(progress)) percent"
    }

    /// "Read in 45 s", "Read in 3 min", "Read in 3 min 20 s". Nil at 5 seconds or less
    /// (too short to be worth showing).
    static func elapsedLabel(seconds: Double) -> String? {
        guard seconds.isFinite, seconds > 5 else { return nil }
        let total: Int = Int(seconds.rounded())
        let minutes: Int = total / 60
        let rest: Int = total % 60
        if minutes == 0 {
            return "Read in \(rest) s"
        }
        if rest == 0 {
            return "Read in \(minutes) min"
        }
        return "Read in \(minutes) min \(rest) s"
    }
}

enum ReaderGeometry {
    /// The focal line (34 % of the FULL screen height, where `ReaderWordArea` puts the word when it
    /// ignores the safe area) expressed in the coordinates of a view that respects the safe area.
    static func focalY(height: CGFloat, insets: EdgeInsets) -> CGFloat {
        let fullHeight: CGFloat = height + insets.top + insets.bottom
        return fullHeight * TideReaderMetrics.focalY - insets.top
    }

    /// Half the height of the tallest thing the word area shows at this font size.
    static func wordHalfHeight(_ fontSize: ReaderFontSize) -> CGFloat {
        return PivotWordView.height(for: fontSize) / 2
    }
}
