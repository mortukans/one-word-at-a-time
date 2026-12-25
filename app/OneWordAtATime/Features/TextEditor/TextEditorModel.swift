// TextEditorModel.swift — the pure decision logic behind the Add / Edit text screen (S05).
// No SwiftUI, no I/O: everything here is unit-tested in TextEditorModelTests.

import Foundation

struct TextEditorModel: Equatable {
    /// What the title field currently holds (never truncated by the model).
    var title: String
    /// What the editor currently holds (never truncated by the model).
    var body: String
    /// The values the screen opened with, or the values of the last successful save.
    private(set) var originalTitle: String
    private(set) var originalBody: String
    /// File name of the last import, stored with a NEW text.
    private(set) var sourceFileName: String?

    /// From this many title characters the live "92 / 100" count is shown.
    static let titleCountThreshold: Int = 80

    static let nearLimitMessage: String = "Getting close to the 20,000 character limit."
    static let emptyBodyMessage: String = "Add some text to save."

    // MARK: Init

    /// A new, empty text.
    init() {
        self.title = ""
        self.body = ""
        self.originalTitle = ""
        self.originalBody = ""
        self.sourceFileName = nil
    }

    init(title: String, body: String) {
        self.title = title
        self.body = body
        self.originalTitle = title
        self.originalBody = body
        self.sourceFileName = nil
    }

    /// Editing an existing text.
    init(text: UserText) {
        self.title = text.title
        self.body = text.body
        self.originalTitle = text.title
        self.originalBody = text.body
        self.sourceFileName = text.sourceFileName
    }

    // MARK: Unsaved changes

    var titleChanged: Bool {
        return title != originalTitle
    }

    var bodyChanged: Bool {
        return body != originalBody
    }

    var hasUnsavedChanges: Bool {
        return titleChanged || bodyChanged
    }

    /// Call after a successful save so that leaving no longer asks about unsaved edits.
    mutating func markSaved() {
        originalTitle = title
        originalBody = body
    }

    // MARK: Validation

    /// The issues that BLOCK saving. An empty title is not one of them: the store saves such a
    /// text as "Untitled text" (LibraryStore.addText / updateText).
    var issues: [TextValidationIssue] {
        let all: [TextValidationIssue] = TextValidation.issues(title: title, body: body)
        return all.filter { (issue: TextValidationIssue) -> Bool in
            switch issue {
            case .emptyTitle:
                return false
            case .titleTooLong:
                return true
            case .emptyBody:
                return true
            case .bodyTooLong:
                return true
            }
        }
    }

    var canSave: Bool {
        return issues.isEmpty
    }

    var bodyCharacterCount: Int {
        return TextValidation.characterCount(body)
    }

    /// Characters beyond the 20,000 limit; 0 when within it.
    var overLimitBy: Int {
        return max(0, bodyCharacterCount - ReaderLimits.maxTextCharacters)
    }

    var isOverLimit: Bool {
        return overLimitBy > 0
    }

    /// From 18,000 characters, including when over the limit.
    var isNearLimit: Bool {
        return TextValidation.isNearLimit(body)
    }

    /// Characters of the normalised title beyond the 100 limit; 0 when within it.
    var titleOverLimitBy: Int {
        let count: Int = TextValidation.characterCount(TextValidation.normalizedTitle(title))
        return max(0, count - ReaderLimits.maxTitleCharacters)
    }

    /// "92 / 100" once the title gets close to its limit, otherwise nil.
    var titleCountLabel: String? {
        let count: Int = TextValidation.characterCount(TextValidation.normalizedTitle(title))
        guard count >= TextEditorModel.titleCountThreshold else {
            return nil
        }
        return "\(count) / \(ReaderLimits.maxTitleCharacters)"
    }

    /// "1,452 / 20,000 characters".
    var counterLabel: String {
        return TextValidation.counterLabel(body)
    }

    /// 0...1 — how full the counter bar is.
    var counterFraction: Double {
        let fraction: Double = Double(bodyCharacterCount) / Double(ReaderLimits.maxTextCharacters)
        return min(max(fraction, 0), 1)
    }

    /// What the line under the counter is about.
    enum Helper: Equatable {
        case emptyBody
        case nearLimit
        case bodyOver(Int)
        case titleOver(Int)

        var english: String {
            switch self {
            case .emptyBody: return TextEditorModel.emptyBodyMessage
            case .nearLimit: return TextEditorModel.nearLimitMessage
            case .bodyOver(let count): return TextEditorModel.overLimitMessage(by: count)
            case .titleOver(let count): return TextEditorModel.titleTooLongMessage(by: count)
            }
        }
    }

    var helperMessage: String? {
        return helper?.english
    }

    /// One line under the counter: the first blocking issue, or the near-limit warning.
    /// Nil when there is nothing to say.
    var helper: Helper? {
        if let first: TextValidationIssue = issues.first {
            switch first {
            case .emptyTitle:
                return nil
            case .titleTooLong:
                return .titleOver(titleOverLimitBy)
            case .emptyBody:
                return .emptyBody
            case .bodyTooLong:
                return .bodyOver(overLimitBy)
            }
        }
        if isNearLimit {
            return .nearLimit
        }
        return nil
    }

    /// True when the helper line is the over-limit or title-too-long error (not a gentle hint).
    var helperIsError: Bool {
        return isOverLimit || titleOverLimitBy > 0
    }

    static func overLimitMessage(by count: Int) -> String {
        let unit: String = count == 1 ? "character" : "characters"
        return "Too long by \(TextEditorModel.grouped(count)) \(unit). Shorten it to save."
    }

    static func titleTooLongMessage(by count: Int) -> String {
        let unit: String = count == 1 ? "character" : "characters"
        return "The title is too long by \(TextEditorModel.grouped(count)) \(unit). Keep it to 100."
    }

    // MARK: Import and paste

    /// Fills the body with the imported text — whole, even when it is over the limit — and the
    /// title only when the title field is empty.
    mutating func applyImport(_ imported: ImportedText) {
        body = imported.body
        sourceFileName = imported.fileName
        if TextValidation.normalizedTitle(title).isEmpty {
            title = imported.suggestedTitle
        }
    }

    /// Pasted text fills an empty editor; otherwise it is added after a blank line.
    /// Nothing is ever cut off.
    mutating func applyPaste(_ pasted: String) {
        guard !pasted.isEmpty else {
            return
        }
        let hasText: Bool = !body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        if hasText {
            body = body + "\n\n" + pasted
        } else {
            body = pasted
        }
    }

    /// True when the editor already holds words an import would replace.
    var hasBodyText: Bool {
        return !body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    // MARK: Helpers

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
