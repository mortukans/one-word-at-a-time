// LibraryStore.swift — user texts, reading progress and bookmarks.
// Everything lives in one JSON file ("library.json") that is rewritten atomically on each change.
// User text is never logged.

import Foundation
import Observation

enum LibraryError: Error, Equatable {
    case saveFailed(String)
    case notFound
}

// MARK: On-disk format

/// The persisted document. `schemaVersion` is 1; collections are optional on read so that a
/// file written by a build that lacked one of them still loads.
private struct LibraryFile: Codable {
    var schemaVersion: Int
    var texts: [UserText]
    var progress: [String: ReadingProgress]
    var bookmarks: [String: Date]
    var quizRecords: [String: QuizRecord]

    enum CodingKeys: String, CodingKey {
        case schemaVersion
        case texts
        case progress
        case bookmarks
        case quizRecords
    }

    init(schemaVersion: Int, texts: [UserText], progress: [String: ReadingProgress], bookmarks: [String: Date], quizRecords: [String: QuizRecord]) {
        self.schemaVersion = schemaVersion
        self.texts = texts
        self.progress = progress
        self.bookmarks = bookmarks
        self.quizRecords = quizRecords
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.schemaVersion = try container.decode(Int.self, forKey: .schemaVersion)
        self.texts = try container.decodeIfPresent([UserText].self, forKey: .texts) ?? []
        self.progress = try container.decodeIfPresent([String: ReadingProgress].self, forKey: .progress) ?? [:]
        self.bookmarks = try container.decodeIfPresent([String: Date].self, forKey: .bookmarks) ?? [:]
        self.quizRecords = try container.decodeIfPresent([String: QuizRecord].self, forKey: .quizRecords) ?? [:]
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(schemaVersion, forKey: .schemaVersion)
        try container.encode(texts, forKey: .texts)
        try container.encode(progress, forKey: .progress)
        try container.encode(bookmarks, forKey: .bookmarks)
        try container.encode(quizRecords, forKey: .quizRecords)
    }
}

/// ISO 8601 dates with milliseconds (so ordering survives a relaunch); plain ISO 8601 is accepted on read.
private enum LibraryDateCoding {
    private static let fractionalFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    private static let plainFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()

    static func string(from date: Date) -> String {
        return fractionalFormatter.string(from: date)
    }

    static func date(from string: String) -> Date? {
        if let date = fractionalFormatter.date(from: string) {
            return date
        }
        return plainFormatter.date(from: string)
    }

    static func makeEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        encoder.dateEncodingStrategy = .custom { (date: Date, encoder: Encoder) throws -> Void in
            var container = encoder.singleValueContainer()
            try container.encode(LibraryDateCoding.string(from: date))
        }
        return encoder
    }

    static func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { (decoder: Decoder) throws -> Date in
            let container = try decoder.singleValueContainer()
            let raw: String = try container.decode(String.self)
            guard let date = LibraryDateCoding.date(from: raw) else {
                throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid ISO 8601 date")
            }
            return date
        }
        return decoder
    }
}

// MARK: Store

@MainActor
@Observable
final class LibraryStore: ReaderProgressSink {
    /// Newest `updatedAt` first.
    private(set) var texts: [UserText] = []
    /// By content key.
    private(set) var progress: [String: ReadingProgress] = [:]
    /// Catalog item id → createdAt.
    private(set) var bookmarks: [String: Date] = [:]
    /// Content key → quiz history.
    private(set) var quizRecords: [String: QuizRecord] = [:]
    private(set) var lastError: LibraryError? = nil
    /// True when an existing file was unreadable; it was renamed to
    /// `store.corrupt-<timestamp>.json` and the store started empty.
    private(set) var loadFailed: Bool = false

    private let directoryURL: URL
    private let fileURL: URL

    static let fileName: String = "library.json"
    static let schemaVersion: Int = 1
    static let untitledTitle: String = "Untitled text"

    /// Default directory: Application Support/OneWordAtATime (created if needed).
    init(directory: URL? = nil) {
        let resolved: URL
        if let directory {
            resolved = directory
        } else {
            resolved = LibraryStore.defaultDirectory()
        }
        self.directoryURL = resolved
        self.fileURL = resolved.appendingPathComponent(LibraryStore.fileName, isDirectory: false)

        do {
            try FileManager.default.createDirectory(at: resolved, withIntermediateDirectories: true, attributes: nil)
        } catch {
            self.lastError = LibraryError.saveFailed(error.localizedDescription)
        }
        load()
    }

    // MARK: Texts

    /// The title is normalised (trimmed, single line); an empty title becomes "Untitled text".
    /// The body is stored exactly as given. Callers validate with `TextValidation` first.
    @discardableResult
    func addText(title: String, body: String, sourceFileName: String?) throws -> UserText {
        let now: Date = Date()
        let text = UserText(
            id: UUID(),
            title: LibraryStore.storedTitle(title),
            body: body,
            createdAt: now,
            updatedAt: now,
            lastOpenedAt: nil,
            contentRevision: 1,
            sourceFileName: sourceFileName
        )

        let previousTexts: [UserText] = texts
        texts.insert(text, at: 0)
        do {
            try persist()
        } catch {
            texts = previousTexts
            throw error
        }
        return text
    }

    /// Rename keeps progress. A changed body bumps `contentRevision` and deletes that text's
    /// progress. Returns true when saved progress existed and was reset.
    @discardableResult
    func updateText(id: UUID, title: String, body: String) throws -> Bool {
        guard let index = texts.firstIndex(where: { (candidate: UserText) -> Bool in candidate.id == id }) else {
            throw LibraryError.notFound
        }

        var updated: UserText = texts[index]
        let newTitle: String = LibraryStore.storedTitle(title)
        let titleChanged: Bool = newTitle != updated.title
        let bodyChanged: Bool = body != updated.body
        guard titleChanged || bodyChanged else {
            return false
        }

        let previousTexts: [UserText] = texts
        let previousProgress: [String: ReadingProgress] = progress

        updated.title = newTitle
        updated.updatedAt = Date()
        var progressReset: Bool = false
        if bodyChanged {
            updated.body = body
            updated.contentRevision += 1
            let key: String = ContentKey.user(id)
            if progress[key] != nil {
                progress[key] = nil
                progressReset = true
            }
        }

        texts.remove(at: index)
        texts.insert(updated, at: 0)

        do {
            try persist()
        } catch {
            texts = previousTexts
            progress = previousProgress
            throw error
        }
        return progressReset
    }

    func deleteText(id: UUID) throws {
        guard let index = texts.firstIndex(where: { (candidate: UserText) -> Bool in candidate.id == id }) else {
            throw LibraryError.notFound
        }

        let previousTexts: [UserText] = texts
        let previousProgress: [String: ReadingProgress] = progress

        texts.remove(at: index)
        progress[ContentKey.user(id)] = nil

        do {
            try persist()
        } catch {
            texts = previousTexts
            progress = previousProgress
            throw error
        }
    }

    func text(id: UUID) -> UserText? {
        return texts.first(where: { (candidate: UserText) -> Bool in candidate.id == id })
    }

    func markOpened(id: UUID) {
        guard let index = texts.firstIndex(where: { (candidate: UserText) -> Bool in candidate.id == id }) else {
            return
        }
        texts[index].lastOpenedAt = Date()
        persistIgnoringThrow()
    }

    /// Title + body, case- and diacritic-insensitive. Empty query returns every text.
    func searchTexts(_ query: String) -> [UserText] {
        let needle: String = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else {
            return texts
        }
        let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]
        return texts.filter { (text: UserText) -> Bool in
            if text.title.range(of: needle, options: options, range: nil, locale: nil) != nil {
                return true
            }
            return text.body.range(of: needle, options: options, range: nil, locale: nil) != nil
        }
    }

    func readable(_ text: UserText) -> ReadableContent {
        return ReadableContent(
            key: ContentKey.user(text.id),
            title: text.title,
            attribution: "Your text",
            body: text.body,
            revision: text.contentRevision
        )
    }

    // MARK: Progress

    /// Nil when nothing is stored or the stored revision differs (stale).
    func progress(for key: String, revision: Int) -> ReadingProgress? {
        guard let stored = progress[key] else {
            return nil
        }
        guard stored.contentRevision == revision else {
            return nil
        }
        return stored
    }

    /// ReaderProgressSink. Written to disk immediately and atomically; a failure sets `lastError`.
    func saveProgress(_ progress: ReadingProgress) {
        self.progress[progress.contentKey] = progress
        persistIgnoringThrow()
    }

    func clearProgress(for key: String) {
        guard progress[key] != nil else {
            return
        }
        progress[key] = nil
        persistIgnoringThrow()
    }

    /// Started, not completed, latest `lastReadAt`.
    var mostRecentInProgress: ReadingProgress? {
        return sortedInProgress().first
    }

    /// Started and not completed, latest first.
    func inProgressKeys() -> [String] {
        return sortedInProgress().map { (entry: ReadingProgress) -> String in entry.contentKey }
    }

    /// Everything read — started or finished — latest `lastReadAt` first.
    func historyKeys() -> [String] {
        let candidates: [ReadingProgress] = progress.values.filter { (entry: ReadingProgress) -> Bool in
            entry.isStarted
        }
        let sorted: [ReadingProgress] = candidates.sorted { (a: ReadingProgress, b: ReadingProgress) -> Bool in
            if a.lastReadAt != b.lastReadAt {
                return a.lastReadAt > b.lastReadAt
            }
            return a.contentKey < b.contentKey
        }
        return sorted.map { (entry: ReadingProgress) -> String in entry.contentKey }
    }

    // MARK: Bookmarks

    func isBookmarked(_ itemID: String) -> Bool {
        return bookmarks[itemID] != nil
    }

    func toggleBookmark(_ itemID: String) {
        if bookmarks[itemID] != nil {
            bookmarks[itemID] = nil
        } else {
            bookmarks[itemID] = Date()
        }
        persistIgnoringThrow()
    }

    // MARK: Quiz records

    func quizRecord(for key: String) -> QuizRecord? {
        return quizRecords[key]
    }

    /// Records one finished quiz attempt. The best score is the highest fraction seen so far;
    /// "last" always reflects the most recent attempt.
    func saveQuizRecord(for key: String, correct: Int, total: Int, length: QuizLength, setsShown: [Int], takenAt: Date = Date()) {
        var bestCorrect: Int = correct
        var bestTotal: Int = total
        if let existing = quizRecords[key] {
            let existingBest: Double = existing.bestTotal > 0 ? Double(existing.bestCorrect) / Double(existing.bestTotal) : 0
            let thisScore: Double = total > 0 ? Double(correct) / Double(total) : 0
            if existingBest >= thisScore {
                bestCorrect = existing.bestCorrect
                bestTotal = existing.bestTotal
            }
        }
        quizRecords[key] = QuizRecord(
            bestCorrect: bestCorrect, bestTotal: bestTotal,
            lastCorrect: correct, lastTotal: total,
            lastLength: length, lastSetsShown: setsShown, lastTakenAt: takenAt
        )
        persistIgnoringThrow()
    }

    // MARK: Reset

    /// Removes texts, progress, bookmarks and quiz records.
    func deleteEverything() throws {
        let previousTexts: [UserText] = texts
        let previousProgress: [String: ReadingProgress] = progress
        let previousBookmarks: [String: Date] = bookmarks
        let previousQuizRecords: [String: QuizRecord] = quizRecords

        texts = []
        progress = [:]
        bookmarks = [:]
        quizRecords = [:]

        do {
            try persist()
        } catch {
            texts = previousTexts
            progress = previousProgress
            bookmarks = previousBookmarks
            quizRecords = previousQuizRecords
            throw error
        }
    }

    // MARK: Private

    private static func defaultDirectory() -> URL {
        let fileManager = FileManager.default
        let base: URL
        if let applicationSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first {
            base = applicationSupport
        } else {
            base = fileManager.temporaryDirectory
        }
        return base.appendingPathComponent("OneWordAtATime", isDirectory: true)
    }

    private static func storedTitle(_ title: String) -> String {
        let normalized: String = TextValidation.normalizedTitle(title)
        return normalized.isEmpty ? LibraryStore.untitledTitle : normalized
    }

    /// Stable sort: newest `updatedAt` first, original order kept for equal dates.
    private static func sortedNewestFirst(_ input: [UserText]) -> [UserText] {
        let indexed: [(offset: Int, element: UserText)] = Array(input.enumerated())
        let sorted = indexed.sorted { (a: (offset: Int, element: UserText), b: (offset: Int, element: UserText)) -> Bool in
            if a.element.updatedAt != b.element.updatedAt {
                return a.element.updatedAt > b.element.updatedAt
            }
            return a.offset < b.offset
        }
        return sorted.map { (entry: (offset: Int, element: UserText)) -> UserText in entry.element }
    }

    private func sortedInProgress() -> [ReadingProgress] {
        let candidates: [ReadingProgress] = progress.values.filter { (entry: ReadingProgress) -> Bool in
            entry.isStarted && !entry.isCompleted
        }
        return candidates.sorted { (a: ReadingProgress, b: ReadingProgress) -> Bool in
            if a.lastReadAt != b.lastReadAt {
                return a.lastReadAt > b.lastReadAt
            }
            return a.contentKey < b.contentKey
        }
    }

    private func load() {
        let fileManager = FileManager.default
        guard fileManager.fileExists(atPath: fileURL.path) else {
            return
        }
        do {
            let data: Data = try Data(contentsOf: fileURL)
            let file: LibraryFile = try LibraryDateCoding.makeDecoder().decode(LibraryFile.self, from: data)
            texts = LibraryStore.sortedNewestFirst(file.texts)
            progress = file.progress
            bookmarks = file.bookmarks
            quizRecords = file.quizRecords
        } catch {
            texts = []
            progress = [:]
            bookmarks = [:]
            quizRecords = [:]
            loadFailed = true
            quarantineUnreadableFile()
        }
    }

    /// Moves the unreadable file aside so the next save cannot destroy it.
    private func quarantineUnreadableFile() {
        let fileManager = FileManager.default
        let timestamp: Int = Int(Date().timeIntervalSince1970)
        var destination: URL = directoryURL.appendingPathComponent("store.corrupt-\(timestamp).json", isDirectory: false)
        var attempt: Int = 1
        while fileManager.fileExists(atPath: destination.path) && attempt < 100 {
            destination = directoryURL.appendingPathComponent("store.corrupt-\(timestamp)-\(attempt).json", isDirectory: false)
            attempt += 1
        }
        do {
            try fileManager.moveItem(at: fileURL, to: destination)
        } catch {
            lastError = LibraryError.saveFailed(error.localizedDescription)
        }
    }

    /// Encodes the whole store and writes it atomically. On failure sets `lastError` and throws it.
    private func persist() throws {
        let file = LibraryFile(
            schemaVersion: LibraryStore.schemaVersion,
            texts: texts,
            progress: progress,
            bookmarks: bookmarks,
            quizRecords: quizRecords
        )
        do {
            let data: Data = try LibraryDateCoding.makeEncoder().encode(file)
            let fileManager = FileManager.default
            if !fileManager.fileExists(atPath: directoryURL.path) {
                try fileManager.createDirectory(at: directoryURL, withIntermediateDirectories: true, attributes: nil)
            }
            try data.write(to: fileURL, options: [.atomic])
        } catch {
            let failure: LibraryError = LibraryError.saveFailed(error.localizedDescription)
            lastError = failure
            throw failure
        }
        if lastError != nil {
            lastError = nil
        }
    }

    /// For non-throwing mutators: the failure is already recorded in `lastError` by `persist()`.
    private func persistIgnoringThrow() {
        do {
            try persist()
        } catch {
            // `lastError` was set by persist(); the in-memory state is kept so the session continues.
        }
    }
}
