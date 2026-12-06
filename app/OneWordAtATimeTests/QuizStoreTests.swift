import XCTest
@testable import OneWordAtATime

@MainActor
final class QuizStoreTests: XCTestCase {
    private func makeDirectory() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("quiz-store-tests-\(UUID().uuidString)", isDirectory: true)
    }
    private func removeDirectory(_ url: URL) { try? FileManager.default.removeItem(at: url) }

    func testSaveAndReadQuizRecord() {
        let dir = makeDirectory(); defer { removeDirectory(dir) }
        let store = LibraryStore(directory: dir)
        let key = ContentKey.builtIn("piece-1")
        XCTAssertNil(store.quizRecord(for: key))

        store.saveQuizRecord(for: key, correct: 2, total: 3, length: .three, setsShown: [1])
        let record = store.quizRecord(for: key)
        XCTAssertEqual(record?.lastCorrect, 2)
        XCTAssertEqual(record?.bestCorrect, 2)
        XCTAssertEqual(record?.lastSetsShown, [1])
        XCTAssertEqual(record?.lastLength, .three)
    }

    func testBestKeepsHighestFractionLastAlwaysUpdates() {
        let dir = makeDirectory(); defer { removeDirectory(dir) }
        let store = LibraryStore(directory: dir)
        let key = ContentKey.builtIn("piece-2")

        store.saveQuizRecord(for: key, correct: 3, total: 3, length: .three, setsShown: [1])
        store.saveQuizRecord(for: key, correct: 1, total: 3, length: .three, setsShown: [2])

        let record = store.quizRecord(for: key)
        XCTAssertEqual(record?.bestCorrect, 3, "best stays at the higher score")
        XCTAssertEqual(record?.lastCorrect, 1, "last reflects the most recent attempt")
        XCTAssertEqual(record?.lastSetsShown, [2])
    }

    func testQuizRecordPersistsAcrossReload() {
        let dir = makeDirectory(); defer { removeDirectory(dir) }
        do {
            let store = LibraryStore(directory: dir)
            store.saveQuizRecord(for: ContentKey.builtIn("piece-3"), correct: 6, total: 6, length: .six, setsShown: [1, 2])
        }
        let reopened = LibraryStore(directory: dir)
        let record = reopened.quizRecord(for: ContentKey.builtIn("piece-3"))
        XCTAssertEqual(record?.bestCorrect, 6)
        XCTAssertEqual(record?.bestTotal, 6)
        XCTAssertEqual(record?.lastLength, .six)
    }

    func testDeleteEverythingClearsQuizRecords() throws {
        let dir = makeDirectory(); defer { removeDirectory(dir) }
        let store = LibraryStore(directory: dir)
        store.saveQuizRecord(for: ContentKey.builtIn("piece-4"), correct: 1, total: 3, length: .three, setsShown: [1])
        try store.deleteEverything()
        XCTAssertNil(store.quizRecord(for: ContentKey.builtIn("piece-4")))
    }
}
