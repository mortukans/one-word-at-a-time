// LibraryRowModel.swift — what one library card shows, and how it is derived from the stores.
// LibraryFormat is pure; LibraryRowBuilder reads AppModel on the main actor.

import Foundation

// MARK: - Filter

enum LibraryFilter: String, CaseIterable, Identifiable {
    case myTexts
    case saved
    case inProgress
    case history

    var id: String {
        return rawValue
    }

    var label: String {
        switch self {
        case .myTexts:
            return "My texts"
        case .saved:
            return "Saved"
        case .inProgress:
            return "In progress"
        case .history:
            return "History"
        }
    }
}

// MARK: - Row

struct LibraryRowModel: Identifiable {
    enum Kind {
        case userText(UserText)
        case catalogItem(CatalogItem)
    }

    /// The content key — unique within any one list.
    let id: String
    let kind: Kind
    let title: String
    let preview: String
    /// "318 words · 2 min · opened today".
    let meta: String
    /// "42%", "Read", "New" or "Saved" — always shown next to the capsule, never colour alone.
    let stateLabel: String
    /// 0...1 for the tide capsule.
    let fraction: Double
    /// What VoiceOver says for the state ("42 percent read").
    let spokenState: String

    var spokenLabel: String {
        return [title, spokenState, preview, meta].joined(separator: ". ")
    }
}

// MARK: - Pure formatting

enum LibraryFormat {
    /// The first ~`limit` characters of a body on one line: every run of spaces and line breaks
    /// becomes a single space; "…" marks a cut.
    static func preview(_ body: String, limit: Int = 80) -> String {
        let safeLimit: Int = max(limit, 1)
        let head: Substring = body.prefix(safeLimit * 4)
        let headWasCut: Bool = head.endIndex != body.endIndex
        let pieces: [Substring] = head.split(whereSeparator: { (character: Character) -> Bool in
            return character.isWhitespace || character.isNewline
        })
        let collapsed: String = pieces.joined(separator: " ")
        if collapsed.count <= safeLimit {
            return headWasCut ? collapsed + "…" : collapsed
        }
        let cut: String = String(collapsed.prefix(safeLimit)).trimmingCharacters(in: .whitespaces)
        return cut + "…"
    }

    /// "opened today", "opened yesterday", "opened Tuesday", "opened 28 Nov", "opened 28 Nov 2025";
    /// "not opened yet" for nil.
    static func lastOpenedLabel(_ date: Date?, now: Date = Date(), calendar: Calendar = Calendar.current,
                                language: AppLanguage = .en) -> String {
        guard let date: Date = date else {
            return language == .en ? "not opened yet" : language == .lv ? "vēl nav atvērts" : "ещё не открыт"
        }
        let startOfNow: Date = calendar.startOfDay(for: now)
        let startOfDate: Date = calendar.startOfDay(for: date)
        let days: Int = calendar.dateComponents([.day], from: startOfDate, to: startOfNow).day ?? 0
        if days <= 0 {
            return language == .en ? "opened today" : language == .lv ? "atvērts šodien" : "открыт сегодня"
        }
        if days == 1 {
            return language == .en ? "opened yesterday" : language == .lv ? "atvērts vakar" : "открыт вчера"
        }

        let formatter: DateFormatter = DateFormatter()
        formatter.locale = Locale(identifier: language == .en ? "en_US" : language.rawValue)
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        if language != .en {
            let opened: String = language == .lv ? "atvērts " : "открыт "
            if days < 7 {
                // Sunday first, as in `Calendar`. "On Tuesday" is a form of its own in both languages.
                let names: [String] = language == .lv
                    ? ["svētdien", "pirmdien", "otrdien", "trešdien", "ceturtdien", "piektdien", "sestdien"]
                    : ["в воскресенье", "в понедельник", "во вторник", "в среду", "в четверг", "в пятницу", "в субботу"]
                return opened + names[(calendar.component(.weekday, from: date) - 1) % 7]
            }
            let sameYear: Bool = calendar.component(.year, from: date) == calendar.component(.year, from: now)
            formatter.dateFormat = sameYear ? (language == .lv ? "d. MMM" : "d MMM") : (language == .lv ? "dd.MM.yyyy." : "dd.MM.yyyy")
            return opened + formatter.string(from: date)
        }
        if days < 7 {
            formatter.dateFormat = "EEEE"
        } else if calendar.component(.year, from: date) == calendar.component(.year, from: now) {
            formatter.dateFormat = "d MMM"
        } else {
            formatter.dateFormat = "d MMM yyyy"
        }
        return "opened " + formatter.string(from: date)
    }

    /// The state shown next to the capsule. `fallback` is used when nothing has been read yet.
    static func state(for progress: ReadingProgress?, fallback: String) -> (label: String, fraction: Double, spoken: String) {
        guard let progress: ReadingProgress = progress else {
            return (label: fallback, fraction: 0, spoken: fallback)
        }
        if progress.isCompleted {
            return (label: "Read", fraction: 1, spoken: "Read")
        }
        if progress.isStarted {
            let percent: Int = ProgressRowStatus.percent(for: progress.fraction)
            return (label: "\(percent)%", fraction: progress.fraction, spoken: "\(percent) percent read")
        }
        return (label: fallback, fraction: 0, spoken: fallback)
    }
}

// MARK: - Word-count cache

/// Counting the words of a 20,000-character text on every redraw is wasteful, so the library
/// screen keeps the counts by text id + revision. Only ever touched from the main thread.
final class LibraryWordCountCache {
    private var counts: [String: Int] = [:]

    func wordCount(for text: UserText) -> Int {
        let key: String = "\(text.id.uuidString)#\(text.contentRevision)"
        if let cached: Int = counts[key] {
            return cached
        }
        let count: Int = Tokenizer.wordCount(text.body)
        counts[key] = count
        return count
    }
}

// MARK: - Builder

@MainActor
enum LibraryRowBuilder {
    /// "2 min left" / "under 1 min left" for the unread part.
    private static func timeLeft(words: Int, fraction: Double, wpm: Int, loc: Localization) -> String {
        let remaining: Int = Int((Double(max(words, 0)) * (1 - min(max(fraction, 0), 1))).rounded())
        return loc.fmt("%@ left", loc.readingTimeLabel(wordCount: remaining, wpm: wpm))
    }

    private static func spoken(_ state: (label: String, fraction: Double, spoken: String), loc: Localization) -> String {
        return state.label.hasSuffix("%") ? loc.percentRead(ProgressRowStatus.percent(for: state.fraction)) : loc(state.spoken)
    }

    /// A personal text. `showTimeLeft` swaps "2 min · opened today" for "1 min left" (In progress).
    static func userRow(_ text: UserText, model: AppModel, cache: LibraryWordCountCache, showTimeLeft: Bool) -> LibraryRowModel {
        let key: String = ContentKey.user(text.id)
        let progress: ReadingProgress? = model.library.progress(for: key, revision: text.contentRevision)
        let state: (label: String, fraction: Double, spoken: String) = LibraryFormat.state(for: progress, fallback: "New")
        let words: Int = cache.wordCount(for: text)
        let wpm: Int = model.preferences.wpm
        let loc: Localization = model.localization

        var metaParts: [String] = [loc.wordsLabel(words)]
        if showTimeLeft {
            metaParts.append(timeLeft(words: words, fraction: state.fraction, wpm: wpm, loc: loc))
        } else {
            metaParts.append(loc.readingTimeLabel(wordCount: words, wpm: wpm))
            metaParts.append(LibraryFormat.lastOpenedLabel(text.lastOpenedAt, language: loc.language))
        }

        return LibraryRowModel(
            id: key,
            kind: LibraryRowModel.Kind.userText(text),
            title: text.title,
            preview: LibraryFormat.preview(text.body),
            meta: metaParts.joined(separator: " · "),
            stateLabel: state.label,
            fraction: state.fraction,
            spokenState: spoken(state, loc: loc)
        )
    }

    /// A bundled piece (Saved, or In progress).
    static func catalogRow(_ item: CatalogItem, model: AppModel, showTimeLeft: Bool) -> LibraryRowModel {
        let key: String = ContentKey.builtIn(item.id)
        let progress: ReadingProgress? = model.library.progress(for: key, revision: item.contentVersion)
        let state: (label: String, fraction: Double, spoken: String) = LibraryFormat.state(for: progress, fallback: "Saved")
        let words: Int = model.catalog.wordCount(for: item)
        let wpm: Int = model.preferences.wpm
        let loc: Localization = model.localization

        var metaParts: [String] = [loc.wordsLabel(words)]
        if showTimeLeft {
            metaParts.append(timeLeft(words: words, fraction: state.fraction, wpm: wpm, loc: loc))
        } else {
            metaParts.append(loc.readingTimeLabel(wordCount: words, wpm: wpm))
        }

        var previewParts: [String] = []
        if let category: CatalogCategory = model.catalog.category(id: item.categoryId) {
            previewParts.append(category.name)
        }
        previewParts.append(item.author)

        return LibraryRowModel(
            id: key,
            kind: LibraryRowModel.Kind.catalogItem(item),
            title: item.title,
            preview: previewParts.joined(separator: " · "),
            meta: metaParts.joined(separator: " · "),
            stateLabel: state.label,
            fraction: state.fraction,
            spokenState: spoken(state, loc: loc)
        )
    }

    static func textRows(_ texts: [UserText], model: AppModel, cache: LibraryWordCountCache) -> [LibraryRowModel] {
        var rows: [LibraryRowModel] = []
        rows.reserveCapacity(texts.count)
        for text in texts {
            rows.append(userRow(text, model: model, cache: cache, showTimeLeft: false))
        }
        return rows
    }

    /// Bookmarked catalog items, newest bookmark first. Bookmarks whose item no longer exists are skipped.
    static func savedRows(model: AppModel) -> [LibraryRowModel] {
        let pairs: [(key: String, value: Date)] = model.library.bookmarks.sorted {
            (a: (key: String, value: Date), b: (key: String, value: Date)) -> Bool in
            if a.value != b.value {
                return a.value > b.value
            }
            return a.key < b.key
        }
        var rows: [LibraryRowModel] = []
        for pair in pairs {
            guard let item: CatalogItem = model.catalog.item(id: pair.key) else {
                continue
            }
            rows.append(catalogRow(item, model: model, showTimeLeft: false))
        }
        return rows
    }

    /// Everything started and not finished, latest first — personal texts and bundled pieces.
    /// Entries that no longer resolve, or whose progress belongs to an older revision, are skipped.
    static func inProgressRows(model: AppModel, cache: LibraryWordCountCache) -> [LibraryRowModel] {
        var rows: [LibraryRowModel] = []
        for key in model.library.inProgressKeys() {
            guard let content: ReadableContent = model.readable(for: key) else {
                continue
            }
            guard let saved: ReadingProgress = model.library.progress(for: key, revision: content.revision) else {
                continue
            }
            guard saved.isStarted, !saved.isCompleted else {
                continue
            }
            if let textID: UUID = ContentKey.userID(from: key) {
                if let text: UserText = model.library.text(id: textID) {
                    rows.append(userRow(text, model: model, cache: cache, showTimeLeft: true))
                }
            } else if let itemID: String = ContentKey.builtInID(from: key) {
                if let item: CatalogItem = model.catalog.item(id: itemID) {
                    rows.append(catalogRow(item, model: model, showTimeLeft: true))
                }
            }
        }
        return rows
    }

    /// Everything read — started or finished — latest first. Personal texts and bundled pieces.
    /// Entries that no longer resolve, or whose progress belongs to an older revision, are skipped.
    static func historyRows(model: AppModel, cache: LibraryWordCountCache) -> [LibraryRowModel] {
        var rows: [LibraryRowModel] = []
        for key in model.library.historyKeys() {
            guard let content: ReadableContent = model.readable(for: key) else {
                continue
            }
            guard let saved: ReadingProgress = model.library.progress(for: key, revision: content.revision) else {
                continue
            }
            guard saved.isStarted else {
                continue
            }
            if let textID: UUID = ContentKey.userID(from: key) {
                if let text: UserText = model.library.text(id: textID) {
                    rows.append(userRow(text, model: model, cache: cache, showTimeLeft: false))
                }
            } else if let itemID: String = ContentKey.builtInID(from: key) {
                if let item: CatalogItem = model.catalog.item(id: itemID) {
                    rows.append(catalogRow(item, model: model, showTimeLeft: false))
                }
            }
        }
        return rows
    }
}
