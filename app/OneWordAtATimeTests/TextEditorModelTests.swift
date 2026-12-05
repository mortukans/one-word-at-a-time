import XCTest
@testable import OneWordAtATime

final class TextEditorModelTests: XCTestCase {
    private func makeImported(title: String, body: String, fileName: String) -> ImportedText {
        return ImportedText(
            suggestedTitle: title,
            body: body,
            fileName: fileName,
            characterCount: TextValidation.characterCount(body)
        )
    }

    // MARK: Unsaved changes

    func testNewEmptyEditorHasNoUnsavedChanges() {
        let model: TextEditorModel = TextEditorModel()
        XCTAssertFalse(model.hasUnsavedChanges)
        XCTAssertFalse(model.titleChanged)
        XCTAssertFalse(model.bodyChanged)
    }

    func testUntouchedExistingTextHasNoUnsavedChanges() {
        let model: TextEditorModel = TextEditorModel(title: "My article", body: "Some words.")
        XCTAssertFalse(model.hasUnsavedChanges)
    }

    func testTitleOnlyChangeIsDetected() {
        var model: TextEditorModel = TextEditorModel(title: "My article", body: "Some words.")
        model.title = "My essay"
        XCTAssertTrue(model.hasUnsavedChanges)
        XCTAssertTrue(model.titleChanged)
        XCTAssertFalse(model.bodyChanged)
    }

    func testBodyOnlyChangeIsDetected() {
        var model: TextEditorModel = TextEditorModel(title: "My article", body: "Some words.")
        model.body = "Some other words."
        XCTAssertTrue(model.hasUnsavedChanges)
        XCTAssertFalse(model.titleChanged)
        XCTAssertTrue(model.bodyChanged)
    }

    func testChangingBackToTheOriginalIsNotAChange() {
        var model: TextEditorModel = TextEditorModel(title: "My article", body: "Some words.")
        model.body = "Different."
        model.body = "Some words."
        XCTAssertFalse(model.hasUnsavedChanges)
    }

    func testMarkSavedClearsUnsavedChanges() {
        var model: TextEditorModel = TextEditorModel()
        model.title = "T"
        model.body = "Words."
        XCTAssertTrue(model.hasUnsavedChanges)
        model.markSaved()
        XCTAssertFalse(model.hasUnsavedChanges)
        XCTAssertEqual(model.originalTitle, "T")
        XCTAssertEqual(model.originalBody, "Words.")
    }

    func testInitFromUserTextCopiesTitleBodyAndFileName() {
        let now: Date = Date()
        let text: UserText = UserText(
            id: UUID(),
            title: "Notes",
            body: "Line one.\nLine two.",
            createdAt: now,
            updatedAt: now,
            lastOpenedAt: nil,
            contentRevision: 3,
            sourceFileName: "notes.txt"
        )
        let model: TextEditorModel = TextEditorModel(text: text)
        XCTAssertEqual(model.title, "Notes")
        XCTAssertEqual(model.body, "Line one.\nLine two.")
        XCTAssertEqual(model.sourceFileName, "notes.txt")
        XCTAssertFalse(model.hasUnsavedChanges)
    }

    // MARK: canSave

    func testEmptyBodyCannotBeSaved() {
        let model: TextEditorModel = TextEditorModel(title: "Title", body: "")
        XCTAssertFalse(model.canSave)
        XCTAssertEqual(model.issues, [TextValidationIssue.emptyBody])
        XCTAssertEqual(model.helperMessage, TextEditorModel.emptyBodyMessage)
        XCTAssertFalse(model.helperIsError)
    }

    func testWhitespaceBodyCannotBeSaved() {
        let model: TextEditorModel = TextEditorModel(title: "Title", body: "  \n\n\t ")
        XCTAssertFalse(model.canSave)
        XCTAssertEqual(model.issues, [TextValidationIssue.emptyBody])
    }

    func testValidTitleAndBodyCanBeSaved() {
        let model: TextEditorModel = TextEditorModel(title: "Title", body: "Some words.")
        XCTAssertTrue(model.canSave)
        XCTAssertEqual(model.issues, [])
        XCTAssertNil(model.helperMessage)
    }

    func testEmptyTitleWithValidBodyCanBeSaved() {
        let model: TextEditorModel = TextEditorModel(title: "   ", body: "Some words.")
        XCTAssertTrue(model.canSave)
        XCTAssertEqual(model.issues, [])
        XCTAssertNil(model.helperMessage)
    }

    func testBodyAtExactLimitCanBeSaved() {
        let body: String = String(repeating: "a", count: 20_000)
        let model: TextEditorModel = TextEditorModel(title: "T", body: body)
        XCTAssertTrue(model.canSave)
        XCTAssertEqual(model.overLimitBy, 0)
        XCTAssertFalse(model.isOverLimit)
        XCTAssertEqual(model.counterFraction, 1.0, accuracy: 0.0001)
        XCTAssertEqual(model.counterLabel, "20,000 / 20,000 characters")
    }

    func testBodyOneOverLimitIsBlocked() {
        let body: String = String(repeating: "a", count: 20_001)
        let model: TextEditorModel = TextEditorModel(title: "T", body: body)
        XCTAssertFalse(model.canSave)
        XCTAssertEqual(model.overLimitBy, 1)
        XCTAssertTrue(model.isOverLimit)
        XCTAssertEqual(model.issues, [TextValidationIssue.bodyTooLong(20_001)])
        XCTAssertEqual(model.counterFraction, 1.0, accuracy: 0.0001)
    }

    func testTitleOf100CharactersCanBeSaved() {
        let title: String = String(repeating: "t", count: 100)
        let model: TextEditorModel = TextEditorModel(title: title, body: "Some words.")
        XCTAssertTrue(model.canSave)
        XCTAssertEqual(model.titleOverLimitBy, 0)
        XCTAssertEqual(model.titleCountLabel, "100 / 100")
    }

    func testTitleOf101CharactersIsBlocked() {
        let title: String = String(repeating: "t", count: 101)
        let model: TextEditorModel = TextEditorModel(title: title, body: "Some words.")
        XCTAssertFalse(model.canSave)
        XCTAssertEqual(model.issues, [TextValidationIssue.titleTooLong(101)])
        XCTAssertEqual(model.titleOverLimitBy, 1)
        XCTAssertEqual(model.titleCountLabel, "101 / 100")
        XCTAssertEqual(model.helperMessage, "The title is too long by 1 character. Keep it to 100.")
        XCTAssertTrue(model.helperIsError)
    }

    func testShortTitleShowsNoCount() {
        let model: TextEditorModel = TextEditorModel(title: "Short", body: "Some words.")
        XCTAssertNil(model.titleCountLabel)
    }

    func testTitleCountAppearsFromThreshold() {
        let below: TextEditorModel = TextEditorModel(title: String(repeating: "t", count: 79), body: "x")
        let at: TextEditorModel = TextEditorModel(title: String(repeating: "t", count: 80), body: "x")
        XCTAssertNil(below.titleCountLabel)
        XCTAssertEqual(at.titleCountLabel, "80 / 100")
    }

    // MARK: Helper messages

    func testNoHelperBelowWarningThreshold() {
        let body: String = String(repeating: "a", count: 17_999)
        let model: TextEditorModel = TextEditorModel(title: "T", body: body)
        XCTAssertFalse(model.isNearLimit)
        XCTAssertNil(model.helperMessage)
    }

    func testNearLimitHelperFrom18000() {
        let body: String = String(repeating: "a", count: 18_000)
        let model: TextEditorModel = TextEditorModel(title: "T", body: body)
        XCTAssertTrue(model.isNearLimit)
        XCTAssertTrue(model.canSave)
        XCTAssertEqual(model.helperMessage, "Getting close to the 20,000 character limit.")
        XCTAssertFalse(model.helperIsError)
    }

    func testNearLimitHelperAtExactLimit() {
        let body: String = String(repeating: "a", count: 20_000)
        let model: TextEditorModel = TextEditorModel(title: "T", body: body)
        XCTAssertEqual(model.helperMessage, "Getting close to the 20,000 character limit.")
    }

    func testOverLimitHelperSingular() {
        let body: String = String(repeating: "a", count: 20_001)
        let model: TextEditorModel = TextEditorModel(title: "T", body: body)
        XCTAssertEqual(model.helperMessage, "Too long by 1 character. Shorten it to save.")
        XCTAssertTrue(model.helperIsError)
        XCTAssertTrue(model.isNearLimit)
    }

    func testOverLimitHelperPluralWithGrouping() {
        let body: String = String(repeating: "a", count: 21_500)
        let model: TextEditorModel = TextEditorModel(title: "T", body: body)
        XCTAssertEqual(model.overLimitBy, 1_500)
        XCTAssertEqual(model.helperMessage, "Too long by 1,500 characters. Shorten it to save.")
    }

    func testCounterFractionIsProportional() {
        let body: String = String(repeating: "a", count: 5_000)
        let model: TextEditorModel = TextEditorModel(title: "T", body: body)
        XCTAssertEqual(model.counterFraction, 0.25, accuracy: 0.0001)
        XCTAssertEqual(model.counterLabel, "5,000 / 20,000 characters")
    }

    // MARK: Import

    func testApplyImportFillsEmptyTitleAndBody() {
        var model: TextEditorModel = TextEditorModel()
        model.applyImport(makeImported(title: "My notes", body: "Imported words.", fileName: "my_notes.txt"))
        XCTAssertEqual(model.title, "My notes")
        XCTAssertEqual(model.body, "Imported words.")
        XCTAssertEqual(model.sourceFileName, "my_notes.txt")
        XCTAssertTrue(model.hasUnsavedChanges)
        XCTAssertTrue(model.canSave)
    }

    func testApplyImportFillsWhitespaceOnlyTitle() {
        var model: TextEditorModel = TextEditorModel()
        model.title = "   "
        model.applyImport(makeImported(title: "My notes", body: "Imported words.", fileName: "my_notes.txt"))
        XCTAssertEqual(model.title, "My notes")
    }

    func testApplyImportKeepsAnExistingTitle() {
        var model: TextEditorModel = TextEditorModel()
        model.title = "Wedding speech"
        model.applyImport(makeImported(title: "draft3", body: "Imported words.", fileName: "draft3.txt"))
        XCTAssertEqual(model.title, "Wedding speech")
        XCTAssertEqual(model.body, "Imported words.")
    }

    func testApplyImportNeverTruncates() {
        let long: String = String(repeating: "b", count: 25_000)
        let imported: ImportedText = makeImported(title: "Long", body: long, fileName: "long.txt")
        XCTAssertTrue(imported.exceedsLimit)

        var model: TextEditorModel = TextEditorModel()
        model.applyImport(imported)
        XCTAssertEqual(model.bodyCharacterCount, 25_000)
        XCTAssertEqual(model.body, long)
        XCTAssertFalse(model.canSave)
        XCTAssertEqual(model.overLimitBy, 5_000)
        XCTAssertEqual(model.helperMessage, "Too long by 5,000 characters. Shorten it to save.")
    }

    func testApplyImportOfDecodedFile() throws {
        let data: Data = Data("First line.\r\nSecond line.".utf8)
        let imported: ImportedText = try TextImporter.decode(data: data, fileName: "two_lines.txt")
        var model: TextEditorModel = TextEditorModel()
        model.applyImport(imported)
        XCTAssertEqual(model.body, "First line.\nSecond line.")
        XCTAssertEqual(model.title, "two lines")
    }

    // MARK: Paste

    func testPasteFillsAnEmptyEditor() {
        var model: TextEditorModel = TextEditorModel()
        model.applyPaste("Pasted words.")
        XCTAssertEqual(model.body, "Pasted words.")
        XCTAssertTrue(model.hasBodyText)
    }

    func testPasteAppendsAfterExistingText() {
        var model: TextEditorModel = TextEditorModel(title: "T", body: "First.")
        model.applyPaste("Second.")
        XCTAssertEqual(model.body, "First.\n\nSecond.")
    }

    func testPasteNeverTruncates() {
        var model: TextEditorModel = TextEditorModel()
        model.applyPaste(String(repeating: "c", count: 30_000))
        XCTAssertEqual(model.bodyCharacterCount, 30_000)
        XCTAssertFalse(model.canSave)
        XCTAssertEqual(model.overLimitBy, 10_000)
    }

    func testEmptyPasteChangesNothing() {
        var model: TextEditorModel = TextEditorModel(title: "T", body: "First.")
        model.applyPaste("")
        XCTAssertEqual(model.body, "First.")
        XCTAssertFalse(model.hasUnsavedChanges)
    }

    // MARK: Notices

    func testImportFailureNoticesAreFriendlyAndDistinct() {
        let unreadable: TextEditorNotice = TextEditorNotice.importFailure(TextImportError.unreadable)
        let notUTF8: TextEditorNotice = TextEditorNotice.importFailure(TextImportError.notUTF8)
        let binary: TextEditorNotice = TextEditorNotice.importFailure(TextImportError.binary)
        let empty: TextEditorNotice = TextEditorNotice.importFailure(TextImportError.empty)
        XCTAssertEqual(notUTF8.title, "This file isn't plain UTF-8 text.")
        let titles: Set<String> = [unreadable.title, notUTF8.title, binary.title, empty.title]
        XCTAssertEqual(titles.count, 4)
        XCTAssertEqual(unreadable.after, TextEditorNotice.After.stay)
    }

    func testProgressResetNoticeCarriesWhatHappensNext() {
        let id: UUID = UUID()
        let notice: TextEditorNotice = TextEditorNotice.progressReset(after: TextEditorNotice.After.leaveAndRead(id))
        XCTAssertEqual(notice.message, "Your place was reset because the text changed.")
        XCTAssertEqual(notice.after, TextEditorNotice.After.leaveAndRead(id))
    }
}
