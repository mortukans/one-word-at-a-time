// TextValidation.swift — rules for user-entered titles and bodies (S05).
// All lengths are counted in Swift Characters (grapheme clusters), never bytes.

import Foundation

enum TextValidationIssue: Equatable {
    case emptyTitle
    case titleTooLong(Int)
    case emptyBody
    case bodyTooLong(Int)
}

enum TextValidation {
    /// User-perceived character count.
    static func characterCount(_ s: String) -> Int {
        return s.count
    }

    /// Trimmed, with line breaks turned into single spaces.
    static func normalizedTitle(_ s: String) -> String {
        let lines: [Substring] = s.split(whereSeparator: { (character: Character) -> Bool in character.isNewline })
        var parts: [String] = []
        for line in lines {
            let trimmed: String = String(line).trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                parts.append(trimmed)
            }
        }
        return parts.joined(separator: " ")
    }

    /// Title: required after trimming, at most 100 Characters.
    /// Body: must contain non-whitespace, at most 20,000 Characters (counted as typed, untrimmed).
    static func issues(title: String, body: String) -> [TextValidationIssue] {
        var result: [TextValidationIssue] = []

        let cleanTitle: String = normalizedTitle(title)
        if cleanTitle.isEmpty {
            result.append(.emptyTitle)
        } else {
            let titleCount: Int = characterCount(cleanTitle)
            if titleCount > ReaderLimits.maxTitleCharacters {
                result.append(.titleTooLong(titleCount))
            }
        }

        let trimmedBody: String = body.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedBody.isEmpty {
            result.append(.emptyBody)
        } else {
            let bodyCount: Int = characterCount(body)
            if bodyCount > ReaderLimits.maxTextCharacters {
                result.append(.bodyTooLong(bodyCount))
            }
        }
        return result
    }

    static func isNearLimit(_ body: String) -> Bool {
        return characterCount(body) >= ReaderLimits.warnTextCharacters
    }

    /// "1,452 / 20,000 characters" (en_US grouping).
    static func counterLabel(_ body: String) -> String {
        let current: String = grouped(characterCount(body))
        let maximum: String = grouped(ReaderLimits.maxTextCharacters)
        return "\(current) / \(maximum) characters"
    }

    private static func grouped(_ value: Int) -> String {
        let formatter: NumberFormatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = true
        formatter.groupingSeparator = ","
        formatter.groupingSize = 3
        formatter.maximumFractionDigits = 0
        return formatter.string(from: NSNumber(value: value)) ?? String(value)
    }
}
