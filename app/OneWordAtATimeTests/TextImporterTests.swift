import XCTest
@testable import OneWordAtATime

final class TextImporterTests: XCTestCase {
    private func utf8(_ string: String) -> Data {
        return Data(string.utf8)
    }

    func testPlainTextDecodes() throws {
        let imported: ImportedText = try TextImporter.decode(data: utf8("Hello world."), fileName: "my_note.txt")
        XCTAssertEqual(imported.body, "Hello world.")
        XCTAssertEqual(imported.fileName, "my_note.txt")
        XCTAssertEqual(imported.suggestedTitle, "my note")
        XCTAssertEqual(imported.characterCount, 12)
        XCTAssertFalse(imported.exceedsLimit)
    }

    func testBOMIsStripped() throws {
        var data: Data = Data([0xEF, 0xBB, 0xBF])
        data.append(utf8("Caf\u{00E9} time"))
        let imported: ImportedText = try TextImporter.decode(data: data, fileName: "bom.txt")
        XCTAssertEqual(imported.body, "Caf\u{00E9} time")
        XCTAssertEqual(imported.characterCount, 9)
        XCTAssertNotEqual(imported.body.unicodeScalars.first?.value, 0xFEFF)
    }

    func testLineEndingsAreNormalized() throws {
        let imported: ImportedText = try TextImporter.decode(data: utf8("one\r\ntwo\rthree\nfour"), fileName: "lines.txt")
        XCTAssertEqual(imported.body, "one\ntwo\nthree\nfour")
        XCTAssertFalse(imported.body.unicodeScalars.contains("\r"))
    }

    func testSurroundingWhitespaceIsTrimmed() throws {
        let imported: ImportedText = try TextImporter.decode(data: utf8("\n\n  body text \r\n\r\n"), fileName: "trim.txt")
        XCTAssertEqual(imported.body, "body text")
    }

    func testInvalidUTF8IsRejected() {
        let data: Data = Data([0x48, 0x69, 0xC3, 0x28])
        XCTAssertThrowsError(try TextImporter.decode(data: data, fileName: "bad.txt")) { error in
            XCTAssertEqual(error as? TextImportError, TextImportError.notUTF8)
        }
    }

    func testNULBytesAreRejectedAsBinary() {
        let data: Data = Data([0x48, 0x69, 0x00, 0x21])
        XCTAssertThrowsError(try TextImporter.decode(data: data, fileName: "image.png")) { error in
            XCTAssertEqual(error as? TextImportError, TextImportError.binary)
        }
    }

    func testEmptyDataIsRejected() {
        XCTAssertThrowsError(try TextImporter.decode(data: Data(), fileName: "empty.txt")) { error in
            XCTAssertEqual(error as? TextImportError, TextImportError.empty)
        }
    }

    func testBOMOnlyAndWhitespaceOnlyAreEmpty() {
        XCTAssertThrowsError(try TextImporter.decode(data: Data([0xEF, 0xBB, 0xBF]), fileName: "bom.txt")) { error in
            XCTAssertEqual(error as? TextImportError, TextImportError.empty)
        }
        XCTAssertThrowsError(try TextImporter.decode(data: utf8(" \r\n\t\n "), fileName: "blank.txt")) { error in
            XCTAssertEqual(error as? TextImportError, TextImportError.empty)
        }
    }

    func testOversizeTextIsNotTruncated() throws {
        let body: String = String(repeating: "a", count: 20_001)
        let imported: ImportedText = try TextImporter.decode(data: utf8(body), fileName: "long.txt")
        XCTAssertEqual(imported.characterCount, 20_001)
        XCTAssertEqual(imported.body.count, 20_001)
        XCTAssertTrue(imported.exceedsLimit)
    }

    func testExactLimitDoesNotExceed() throws {
        let body: String = String(repeating: "a", count: 20_000)
        let imported: ImportedText = try TextImporter.decode(data: utf8(body), fileName: "limit.txt")
        XCTAssertEqual(imported.characterCount, 20_000)
        XCTAssertFalse(imported.exceedsLimit)
    }

    func testSuggestedTitleFallsBackWhenFileNameIsEmpty() throws {
        let imported: ImportedText = try TextImporter.decode(data: utf8("text"), fileName: ".txt")
        XCTAssertFalse(imported.suggestedTitle.isEmpty)
        XCTAssertLessThanOrEqual(imported.suggestedTitle.count, 100)
    }

    func testSuggestedTitleIsCappedAtTitleLimit() throws {
        let longName: String = String(repeating: "n", count: 150) + ".txt"
        let imported: ImportedText = try TextImporter.decode(data: utf8("text"), fileName: longName)
        XCTAssertEqual(imported.suggestedTitle.count, 100)
    }

    func testImportFileReadsFromDisk() throws {
        let directory: URL = FileManager.default.temporaryDirectory
            .appendingPathComponent("importer-tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true, attributes: nil)
        defer { try? FileManager.default.removeItem(at: directory) }

        let url: URL = directory.appendingPathComponent("Evening Notes.txt", isDirectory: false)
        try utf8("first line\r\nsecond line\r\n").write(to: url, options: [.atomic])

        let imported: ImportedText = try TextImporter.importFile(at: url)
        XCTAssertEqual(imported.body, "first line\nsecond line")
        XCTAssertEqual(imported.fileName, "Evening Notes.txt")
        XCTAssertEqual(imported.suggestedTitle, "Evening Notes")
    }

    func testImportFileMissingIsUnreadable() {
        let url: URL = FileManager.default.temporaryDirectory
            .appendingPathComponent("does-not-exist-\(UUID().uuidString).txt", isDirectory: false)
        XCTAssertThrowsError(try TextImporter.importFile(at: url)) { error in
            XCTAssertEqual(error as? TextImportError, TextImportError.unreadable)
        }
    }
}
