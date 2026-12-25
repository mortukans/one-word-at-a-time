import XCTest
@testable import OneWordAtATime

@MainActor
final class LibraryStoreTests: XCTestCase {
    // MARK: Helpers

    /// A unique directory per test. Callers remove it with `removeDirectory` in a `defer`.
    private func makeDirectory() -> URL {
        return FileManager.default.temporaryDirectory
            .appendingPathComponent("library-store-tests-\(UUID().uuidString)", isDirectory: true)
    }

    private func removeDirectory(_ url: URL) {
        try? FileManager.default.removeItem(at: url)
    }

    private func makeProgress(key: String, revision: Int, index: Int, completed: Bool = false, at seconds: TimeInterval) -> ReadingProgress {
        return ReadingProgress(
            contentKey: key,
            contentRevision: revision,
            resumeWordIndex: index,
            tokenCountAtSave: 100,
            isCompleted: completed,
            lastReadAt: Date(timeIntervalSince1970: seconds),
            accumulatedReadSeconds: 12.5
        )
    }

    // MARK: CRUD + persistence

    func testStartsEmptyWithoutFile() {
        let directory: URL = makeDirectory()
        defer { removeDirectory(directory) }

        let store = LibraryStore(directory: directory)
        XCTAssertTrue(store.texts.isEmpty)
        XCTAssertTrue(store.progress.isEmpty)
        XCTAssertTrue(store.bookmarks.isEmpty)
        XCTAssertNil(store.lastError)
        XCTAssertFalse(store.loadFailed)
    }

    func testAddTextPersistsAcrossInstances() throws {
        let directory: URL = makeDirectory()
        defer { removeDirectory(directory) }

        let store = LibraryStore(directory: directory)
        let added: UserText = try store.addText(title: "  My note \n", body: "One two three.", sourceFileName: "note.txt")
        XCTAssertEqual(added.title, "My note")
        XCTAssertEqual(added.body, "One two three.")
        XCTAssertEqual(added.contentRevision, 1)
        XCTAssertEqual(added.sourceFileName, "note.txt")
        XCTAssertNil(added.lastOpenedAt)
        XCTAssertEqual(store.texts.count, 1)
        XCTAssertNil(store.lastError)

        let reloaded = LibraryStore(directory: directory)
        XCTAssertFalse(reloaded.loadFailed)
        XCTAssertEqual(reloaded.texts.count, 1)
        let loaded: UserText = try XCTUnwrap(reloaded.text(id: added.id))
        XCTAssertEqual(loaded.title, "My note")
        XCTAssertEqual(loaded.body, "One two three.")
        XCTAssertEqual(loaded.contentRevision, 1)
        XCTAssertEqual(loaded.sourceFileName, "note.txt")
        XCTAssertEqual(loaded.createdAt.timeIntervalSince1970, added.createdAt.timeIntervalSince1970, accuracy: 0.01)
    }

    func testEmptyTitleBecomesUntitled() throws {
        let directory: URL = makeDirectory()
        defer { removeDirectory(directory) }

        let store = LibraryStore(directory: directory)
        let added: UserText = try store.addText(title: "   ", body: "Body", sourceFileName: nil)
        XCTAssertEqual(added.title, "Untitled text")
    }

    func testUnicodeBodyRoundTrips() throws {
        let directory: URL = makeDirectory()
        defer { removeDirectory(directory) }

        let body: String = "Caf\u{00E9} \u{2014} na\u{00EF}ve \u{1F468}\u{200D}\u{1F469}\u{200D}\u{1F467}\u{200D}\u{1F466}\n\"quoted\" \u{05E9}\u{05DC}\u{05D5}\u{05DD}"
        let store = LibraryStore(directory: directory)
        let added: UserText = try store.addText(title: "Unicode", body: body, sourceFileName: nil)

        let reloaded = LibraryStore(directory: directory)
        XCTAssertEqual(reloaded.text(id: added.id)?.body, body)
    }

    func testNewestFirstOrderingSurvivesReload() throws {
        let directory: URL = makeDirectory()
        defer { removeDirectory(directory) }

        let store = LibraryStore(directory: directory)
        let first: UserText = try store.addText(title: "First", body: "a", sourceFileName: nil)
        let second: UserText = try store.addText(title: "Second", body: "b", sourceFileName: nil)
        XCTAssertEqual(store.texts.map { $0.id }, [second.id, first.id])

        try store.updateText(id: first.id, title: "First renamed", body: "a")
        XCTAssertEqual(store.texts.map { $0.id }, [first.id, second.id])

        let reloaded = LibraryStore(directory: directory)
        XCTAssertEqual(reloaded.texts.map { $0.id }, [first.id, second.id])
        XCTAssertEqual(reloaded.texts.first?.title, "First renamed")
    }

    func testDeleteTextRemovesTextAndItsProgress() throws {
        let directory: URL = makeDirectory()
        defer { removeDirectory(directory) }

        let store = LibraryStore(directory: directory)
        let keep: UserText = try store.addText(title: "Keep", body: "a b c", sourceFileName: nil)
        let drop: UserText = try store.addText(title: "Drop", body: "d e f", sourceFileName: nil)
        store.saveProgress(makeProgress(key: ContentKey.user(drop.id), revision: 1, index: 2, at: 1_700_000_000))
        store.saveProgress(makeProgress(key: ContentKey.user(keep.id), revision: 1, index: 1, at: 1_700_000_100))

        try store.deleteText(id: drop.id)
        XCTAssertNil(store.text(id: drop.id))
        XCTAssertNil(store.progress[ContentKey.user(drop.id)])
        XCTAssertNotNil(store.progress[ContentKey.user(keep.id)])

        let reloaded = LibraryStore(directory: directory)
        XCTAssertEqual(reloaded.texts.map { $0.id }, [keep.id])
        XCTAssertNil(reloaded.progress[ContentKey.user(drop.id)])
        XCTAssertNotNil(reloaded.progress[ContentKey.user(keep.id)])
    }

    func testMissingIDsThrowNotFound() {
        let directory: URL = makeDirectory()
        defer { removeDirectory(directory) }

        let store = LibraryStore(directory: directory)
        XCTAssertThrowsError(try store.deleteText(id: UUID())) { error in
            XCTAssertEqual(error as? LibraryError, LibraryError.notFound)
        }
        XCTAssertThrowsError(try store.updateText(id: UUID(), title: "x", body: "y")) { error in
            XCTAssertEqual(error as? LibraryError, LibraryError.notFound)
        }
        XCTAssertNil(store.text(id: UUID()))
    }

    func testMarkOpenedPersists() throws {
        let directory: URL = makeDirectory()
        defer { removeDirectory(directory) }

        let store = LibraryStore(directory: directory)
        let added: UserText = try store.addText(title: "Open me", body: "words", sourceFileName: nil)
        store.markOpened(id: added.id)
        XCTAssertNotNil(store.text(id: added.id)?.lastOpenedAt)

        let reloaded = LibraryStore(directory: directory)
        XCTAssertNotNil(reloaded.text(id: added.id)?.lastOpenedAt)
    }

    // MARK: Editing and progress

    func testRenameKeepsProgressAndRevision() throws {
        let directory: URL = makeDirectory()
        defer { removeDirectory(directory) }

        let store = LibraryStore(directory: directory)
        let added: UserText = try store.addText(title: "Old", body: "one two three four", sourceFileName: nil)
        let key: String = ContentKey.user(added.id)
        let saved: ReadingProgress = makeProgress(key: key, revision: 1, index: 2, at: 1_700_000_000)
        store.saveProgress(saved)

        let reset: Bool = try store.updateText(id: added.id, title: "New", body: "one two three four")
        XCTAssertFalse(reset)
        XCTAssertEqual(store.text(id: added.id)?.title, "New")
        XCTAssertEqual(store.text(id: added.id)?.contentRevision, 1)
        XCTAssertEqual(store.progress(for: key, revision: 1), saved)

        let reloaded = LibraryStore(directory: directory)
        XCTAssertEqual(reloaded.text(id: added.id)?.title, "New")
        XCTAssertEqual(reloaded.progress(for: key, revision: 1), saved)
    }

    func testBodyEditResetsProgressAndBumpsRevision() throws {
        let directory: URL = makeDirectory()
        defer { removeDirectory(directory) }

        let store = LibraryStore(directory: directory)
        let added: UserText = try store.addText(title: "Title", body: "one two three four", sourceFileName: nil)
        let key: String = ContentKey.user(added.id)
        store.saveProgress(makeProgress(key: key, revision: 1, index: 2, at: 1_700_000_000))

        let reset: Bool = try store.updateText(id: added.id, title: "Title", body: "one two three four five")
        XCTAssertTrue(reset)
        XCTAssertEqual(store.text(id: added.id)?.contentRevision, 2)
        XCTAssertEqual(store.text(id: added.id)?.body, "one two three four five")
        XCTAssertNil(store.progress[key])
        XCTAssertNil(store.progress(for: key, revision: 2))
        XCTAssertNil(store.progress(for: key, revision: 1))

        let reloaded = LibraryStore(directory: directory)
        XCTAssertEqual(reloaded.text(id: added.id)?.contentRevision, 2)
        XCTAssertNil(reloaded.progress[key])
    }

    func testBodyEditWithoutSavedProgressBumpsRevisionAndReportsNoReset() throws {
        let directory: URL = makeDirectory()
        defer { removeDirectory(directory) }

        let store = LibraryStore(directory: directory)
        let added: UserText = try store.addText(title: "Title", body: "one", sourceFileName: nil)
        let reset: Bool = try store.updateText(id: added.id, title: "Title", body: "one two")
        XCTAssertFalse(reset)
        XCTAssertEqual(store.text(id: added.id)?.contentRevision, 2)
    }

    func testUnchangedUpdateIsANoOp() throws {
        let directory: URL = makeDirectory()
        defer { removeDirectory(directory) }

        let store = LibraryStore(directory: directory)
        let added: UserText = try store.addText(title: "Same", body: "same body", sourceFileName: nil)
        let reset: Bool = try store.updateText(id: added.id, title: "Same", body: "same body")
        XCTAssertFalse(reset)
        XCTAssertEqual(store.text(id: added.id)?.contentRevision, 1)
        XCTAssertEqual(store.text(id: added.id)?.updatedAt, added.updatedAt)
    }

    func testStaleRevisionProgressReturnsNil() {
        let directory: URL = makeDirectory()
        defer { removeDirectory(directory) }

        let store = LibraryStore(directory: directory)
        let key: String = ContentKey.builtIn("poems-tide")
        let saved: ReadingProgress = makeProgress(key: key, revision: 1, index: 7, at: 1_700_000_000)
        store.saveProgress(saved)

        XCTAssertEqual(store.progress(for: key, revision: 1), saved)
        XCTAssertNil(store.progress(for: key, revision: 2))
        XCTAssertNil(store.progress(for: "built-in:unknown", revision: 1))
    }

    func testProgressPersistsAndClears() {
        let directory: URL = makeDirectory()
        defer { removeDirectory(directory) }

        let store = LibraryStore(directory: directory)
        let key: String = ContentKey.builtIn("essays-quiet")
        let saved: ReadingProgress = makeProgress(key: key, revision: 3, index: 40, at: 1_700_000_000)
        store.saveProgress(saved)
        XCTAssertNil(store.lastError)

        let reloaded = LibraryStore(directory: directory)
        XCTAssertEqual(reloaded.progress(for: key, revision: 3), saved)

        reloaded.clearProgress(for: key)
        XCTAssertNil(reloaded.progress[key])

        let again = LibraryStore(directory: directory)
        XCTAssertNil(again.progress[key])
    }

    func testInProgressQueries() {
        let directory: URL = makeDirectory()
        defer { removeDirectory(directory) }

        let store = LibraryStore(directory: directory)
        XCTAssertNil(store.mostRecentInProgress)
        XCTAssertEqual(store.inProgressKeys(), [])

        store.saveProgress(makeProgress(key: "built-in:older", revision: 1, index: 5, at: 1_700_000_000))
        store.saveProgress(makeProgress(key: "built-in:newer", revision: 1, index: 9, at: 1_700_000_500))
        store.saveProgress(makeProgress(key: "built-in:not-started", revision: 1, index: 0, at: 1_700_000_900))
        store.saveProgress(makeProgress(key: "built-in:finished", revision: 1, index: 0, completed: true, at: 1_700_001_000))

        XCTAssertEqual(store.inProgressKeys(), ["built-in:newer", "built-in:older"])
        XCTAssertEqual(store.mostRecentInProgress?.contentKey, "built-in:newer")

        let reloaded = LibraryStore(directory: directory)
        XCTAssertEqual(reloaded.inProgressKeys(), ["built-in:newer", "built-in:older"])
    }

    // MARK: Search

    func testSearchTexts() throws {
        let directory: URL = makeDirectory()
        defer { removeDirectory(directory) }

        let store = LibraryStore(directory: directory)
        let cafe: UserText = try store.addText(title: "Caf\u{00E9} notes", body: "Morning pages.", sourceFileName: nil)
        let other: UserText = try store.addText(title: "Shopping", body: "A NA\u{00CF}VE list of things.", sourceFileName: nil)

        XCTAssertEqual(store.searchTexts("cafe").map { $0.id }, [cafe.id])
        XCTAssertEqual(store.searchTexts("CAF\u{00C9}").map { $0.id }, [cafe.id])
        XCTAssertEqual(store.searchTexts("naive").map { $0.id }, [other.id])
        XCTAssertEqual(store.searchTexts("  shopping  ").map { $0.id }, [other.id])
        XCTAssertEqual(store.searchTexts("zebra"), [])
        XCTAssertEqual(store.searchTexts("").count, 2)
        XCTAssertEqual(store.searchTexts("   ").count, 2)
    }

    func testReadable() throws {
        let directory: URL = makeDirectory()
        defer { removeDirectory(directory) }

        let store = LibraryStore(directory: directory)
        let added: UserText = try store.addText(title: "Mine", body: "some body", sourceFileName: nil)
        let content: ReadableContent = store.readable(added)
        XCTAssertEqual(content.key, ContentKey.user(added.id))
        XCTAssertEqual(content.title, "Mine")
        XCTAssertEqual(content.attribution, "Your text")
        XCTAssertEqual(content.body, "some body")
        XCTAssertEqual(content.revision, 1)
    }

    // MARK: Bookmarks

    func testBookmarksToggleAndPersist() {
        let directory: URL = makeDirectory()
        defer { removeDirectory(directory) }

        let store = LibraryStore(directory: directory)
        XCTAssertFalse(store.isBookmarked("poems-tide"))
        store.toggleBookmark("poems-tide")
        store.toggleBookmark("essays-quiet")
        XCTAssertTrue(store.isBookmarked("poems-tide"))
        XCTAssertTrue(store.isBookmarked("essays-quiet"))

        let reloaded = LibraryStore(directory: directory)
        XCTAssertTrue(reloaded.isBookmarked("poems-tide"))
        XCTAssertTrue(reloaded.isBookmarked("essays-quiet"))
        XCTAssertEqual(reloaded.bookmarks.count, 2)

        reloaded.toggleBookmark("poems-tide")
        XCTAssertFalse(reloaded.isBookmarked("poems-tide"))

        let again = LibraryStore(directory: directory)
        XCTAssertFalse(again.isBookmarked("poems-tide"))
        XCTAssertTrue(again.isBookmarked("essays-quiet"))
    }

    // MARK: Reset

    func testDeleteEverything() throws {
        let directory: URL = makeDirectory()
        defer { removeDirectory(directory) }

        let store = LibraryStore(directory: directory)
        let added: UserText = try store.addText(title: "Gone soon", body: "words", sourceFileName: nil)
        store.saveProgress(makeProgress(key: ContentKey.user(added.id), revision: 1, index: 1, at: 1_700_000_000))
        store.toggleBookmark("poems-tide")

        try store.deleteEverything()
        XCTAssertTrue(store.texts.isEmpty)
        XCTAssertTrue(store.progress.isEmpty)
        XCTAssertTrue(store.bookmarks.isEmpty)
        XCTAssertNil(store.lastError)

        let reloaded = LibraryStore(directory: directory)
        XCTAssertFalse(reloaded.loadFailed)
        XCTAssertTrue(reloaded.texts.isEmpty)
        XCTAssertTrue(reloaded.progress.isEmpty)
        XCTAssertTrue(reloaded.bookmarks.isEmpty)
    }

    // MARK: Failure handling

    func testCorruptFileIsQuarantinedAndStoreStartsEmpty() throws {
        let directory: URL = makeDirectory()
        defer { removeDirectory(directory) }

        let fileManager = FileManager.default
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true, attributes: nil)
        let fileURL: URL = directory.appendingPathComponent("library.json", isDirectory: false)
        try Data("{ this is not json".utf8).write(to: fileURL, options: [.atomic])

        let store = LibraryStore(directory: directory)
        XCTAssertTrue(store.loadFailed)
        XCTAssertTrue(store.texts.isEmpty)
        XCTAssertTrue(store.progress.isEmpty)
        XCTAssertTrue(store.bookmarks.isEmpty)

        let names: [String] = try fileManager.contentsOfDirectory(atPath: directory.path)
        let quarantined: [String] = names.filter { $0.hasPrefix("store.corrupt-") && $0.hasSuffix(".json") }
        XCTAssertEqual(quarantined.count, 1)
        XCTAssertFalse(names.contains("library.json"))

        // The store is usable again straight away.
        let added: UserText = try store.addText(title: "After recovery", body: "still works", sourceFileName: nil)
        let reloaded = LibraryStore(directory: directory)
        XCTAssertFalse(reloaded.loadFailed)
        XCTAssertEqual(reloaded.texts.map { $0.id }, [added.id])
    }

    func testWrongShapeJSONIsTreatedAsCorrupt() throws {
        let directory: URL = makeDirectory()
        defer { removeDirectory(directory) }

        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true, attributes: nil)
        let fileURL: URL = directory.appendingPathComponent("library.json", isDirectory: false)
        try Data("[1, 2, 3]".utf8).write(to: fileURL, options: [.atomic])

        let store = LibraryStore(directory: directory)
        XCTAssertTrue(store.loadFailed)
        XCTAssertTrue(store.texts.isEmpty)
    }

    func testFileWithOnlySchemaVersionLoadsEmpty() throws {
        let directory: URL = makeDirectory()
        defer { removeDirectory(directory) }

        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true, attributes: nil)
        let fileURL: URL = directory.appendingPathComponent("library.json", isDirectory: false)
        try Data("{\"schemaVersion\": 1}".utf8).write(to: fileURL, options: [.atomic])

        let store = LibraryStore(directory: directory)
        XCTAssertFalse(store.loadFailed)
        XCTAssertTrue(store.texts.isEmpty)
    }

    func testSavedFileDeclaresSchemaVersionOne() throws {
        let directory: URL = makeDirectory()
        defer { removeDirectory(directory) }

        let store = LibraryStore(directory: directory)
        try store.addText(title: "Schema", body: "check", sourceFileName: nil)

        let fileURL: URL = directory.appendingPathComponent("library.json", isDirectory: false)
        let data: Data = try Data(contentsOf: fileURL)
        let object: Any = try JSONSerialization.jsonObject(with: data, options: [])
        let dictionary: [String: Any] = try XCTUnwrap(object as? [String: Any])
        XCTAssertEqual(dictionary["schemaVersion"] as? Int, 1)
        XCTAssertNotNil(dictionary["texts"])
        XCTAssertNotNil(dictionary["progress"])
        XCTAssertNotNil(dictionary["bookmarks"])
    }

    func testWriteFailureSetsLastErrorAndThrows() throws {
        let root: URL = makeDirectory()
        defer { removeDirectory(root) }

        // A regular file where the store's parent directory should be: every write must fail.
        let fileManager = FileManager.default
        try fileManager.createDirectory(at: root, withIntermediateDirectories: true, attributes: nil)
        let blocker: URL = root.appendingPathComponent("blocker", isDirectory: false)
        try Data("x".utf8).write(to: blocker, options: [.atomic])
        let impossible: URL = blocker.appendingPathComponent("store", isDirectory: true)

        let store = LibraryStore(directory: impossible)
        XCTAssertFalse(store.loadFailed)

        XCTAssertThrowsError(try store.addText(title: "Nope", body: "cannot be saved", sourceFileName: nil)) { error in
            guard let libraryError = error as? LibraryError, case LibraryError.saveFailed = libraryError else {
                XCTFail("Expected LibraryError.saveFailed")
                return
            }
        }
        XCTAssertTrue(store.texts.isEmpty, "A failed save must not leave an unsaved text in memory")
        XCTAssertNotNil(store.lastError)

        // Non-throwing mutators record the failure instead of crashing.
        store.toggleBookmark("poems-tide")
        XCTAssertNotNil(store.lastError)
        store.saveProgress(makeProgress(key: "built-in:poems-tide", revision: 1, index: 3, at: 1_700_000_000))
        XCTAssertNotNil(store.lastError)

        XCTAssertThrowsError(try store.deleteEverything())
    }

    // MARK: Places saved by 1.1

    /// 1.1 counted a web address or a whole Chinese sentence as one word; 1.1.1 shows it in
    /// several steps. A place saved before the update must stay at the same word.
    func testPlaceSavedBeforeLongRunsWereCutStaysAtTheSameWord() throws {
        let directory: URL = makeDirectory()
        defer { removeDirectory(directory) }
        let store = LibraryStore(directory: directory)
        let model = AppModel(library: store)
        let body: String = "Intro words here. https://example.com/articles/2026/12/a-very-long-address-that-never-ends?page=2 "
            + "今天天气很好，我们一起去公园散步吧。 After these comes the rest."
        let content: ReadableContent = store.readable(try store.addText(title: "Old", body: body, sourceFileName: nil))
        let tokens: [String] = Tokenizer.tokenize(body).map { $0.text }

        func place(_ index: Int, of count: Int) -> Int {
            store.saveProgress(ReadingProgress(contentKey: content.key, contentRevision: content.revision, resumeWordIndex: index,
                                               tokenCountAtSave: count, isCompleted: false, lastReadAt: Date(), accumulatedReadSeconds: 9))
            return model.resumeIndex(for: content)
        }
        XCTAssertEqual(tokens[place(1, of: 10)], "words")
        XCTAssertEqual(tokens[place(3, of: 10)], "https://example.com/articles/")
        XCTAssertEqual(tokens[place(5, of: 10)], "After")
        XCTAssertEqual(tokens[place(9, of: 10)], "rest.")
        // Saved by this version: used as it is.
        XCTAssertEqual(place(5, of: tokens.count), 5)

        store.saveProgress(ReadingProgress(contentKey: content.key, contentRevision: content.revision, resumeWordIndex: 0,
                                           tokenCountAtSave: 10, isCompleted: true, lastReadAt: Date(), accumulatedReadSeconds: 9))
        XCTAssertEqual(model.progress(for: content)?.isCompleted, true)
        XCTAssertEqual(LibraryStore(directory: directory).progress(for: content.key, revision: content.revision)?.isCompleted, true)
    }
}
